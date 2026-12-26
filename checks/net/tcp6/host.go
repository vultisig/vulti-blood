package main

import (
	"crypto/sha256"
	"encoding/binary"
	"fmt"
	"hash"
	"math"
	"math/rand/v2"
	"os"
)

// Host is one TCP stack with one address. Times are nanoseconds of the
// harness's own clock.
type Host interface {
	Receive(now int64, pkts [][]byte)
	// Poll gives what is to be sent and when to come back (never: math.MaxInt64).
	Poll(now int64) ([][]byte, int64)
	Dial(now int64, to [16]byte, port uint16) Conn
	Listen(port uint16)
	Accept(now int64, port uint16) Conn // nil if there is none
	Close()
}

type State int

const (
	Connecting State = iota
	Open
	PeerFinished
	Closed
	Reset
	Refused
	TimedOut
	Other
)

func (s State) String() string {
	return [...]string{"connecting", "open", "peer finished", "closed", "reset", "refused", "timed out", "other"}[s]
}

// Conn never blocks: Write takes what fits, Read gives what is there.
type Conn interface {
	Write(b []byte) int
	Read(max int) []byte
	CloseWrite()
	State() State
	Release()
}

// TCP6_TRACE=1 prints every packet.
var trace = os.Getenv("TCP6_TRACE") != ""

const never = int64(math.MaxInt64)
const ms = int64(1e6)

var addrA = [16]byte{0xfd, 0x7a, 0x11, 0x5c, 0xa1, 0xe0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1}
var addrB = [16]byte{0xfd, 0x7a, 0x11, 0x5c, 0xa1, 0xe0, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2}

// Faults of the network; of 1000 packets.
type Faults struct {
	Loss, Twice, Late int
	Delay             int64 // ms
	// Packets the relay keeps, and how many it passes on in a ms. 0: no relay.
	Queue, PerMs int
}

type flying struct {
	at  int64
	pkt []byte
}

// wire is one direction.
type wire struct {
	f             Faults
	r             *rand.Rand
	fly           []flying
	free          int64
	sent, dropped int
	tooLong       int
}

func (w *wire) throw(now int64, pkt []byte) {
	w.sent++
	if trace {
		t := pkt[40:]
		if pkt[6] == 6 {
			fmt.Printf("%9.1f %02x seq %10d ack %10d win %5d len %d\n", float64(now)/1e6-1000, pkt[23], binary.BigEndian.Uint32(t[4:]), binary.BigEndian.Uint32(t[8:]), binary.BigEndian.Uint16(t[14:]), len(t)-int(t[12]>>4)*4)
		}
	}
	if len(pkt) > 1280 {
		w.tooLong++
	}
	at := now + w.f.Delay*ms
	if w.f.Queue > 0 {
		each := ms / int64(w.f.PerMs)
		free := max(w.free, now)
		if (free-now)/each >= int64(w.f.Queue) {
			w.dropped++
			return
		}
		w.free = free + each
		at = w.free + w.f.Delay*ms
	}
	if w.r.IntN(1000) < w.f.Loss {
		w.dropped++
		return
	}
	if w.r.IntN(1000) < w.f.Late {
		at += ms + w.r.Int64N((w.f.Delay/2+10)*ms)
	}
	if w.r.IntN(1000) < w.f.Twice {
		w.land(at+w.r.Int64N(5*ms), pkt)
	}
	w.land(at, pkt)
}

func (w *wire) land(at int64, pkt []byte) {
	i := len(w.fly)
	for i > 0 && w.fly[i-1].at > at {
		i--
	}
	w.fly = append(w.fly, flying{})
	copy(w.fly[i+1:], w.fly[i:])
	w.fly[i] = flying{at, pkt}
}

func (w *wire) take(now int64) (out [][]byte) {
	n := 0
	for n < len(w.fly) && w.fly[n].at <= now {
		out = append(out, w.fly[n].pkt)
		n++
	}
	w.fly = w.fly[n:]
	return
}

// Net is two hosts and the wires between them.
type Net struct {
	a, b   Host
	ab, ba wire
	now    int64
	next   int64
}

func newNet(a, b Host, f Faults, seed uint64) *Net {
	return &Net{a: a, b: b, now: 1000 * ms,
		ab: wire{f: f, r: rand.New(rand.NewPCG(seed, 1))}, ba: wire{f: f, r: rand.New(rand.NewPCG(seed, 2))}}
}

// step delivers and sends what is due now.
func (n *Net) step() {
	if p := n.ab.take(n.now); p != nil {
		n.b.Receive(n.now, p)
	}
	if p := n.ba.take(n.now); p != nil {
		n.a.Receive(n.now, p)
	}
	out, t1 := n.a.Poll(n.now)
	for _, p := range out {
		n.ab.throw(n.now, p)
	}
	out, t2 := n.b.Poll(n.now)
	for _, p := range out {
		n.ba.throw(n.now, p)
	}
	n.next = min(t1, t2)
}

// advance goes on to the next event, or to `until` if that is earlier.
func (n *Net) advance(until int64) bool {
	at := min(n.next, until)
	if len(n.ab.fly) > 0 {
		at = min(at, n.ab.fly[0].at)
	}
	if len(n.ba.fly) > 0 {
		at = min(at, n.ba.fly[0].at)
	}
	if at == never {
		return false
	}
	n.now = max(n.now, at)
	return true
}

// End is a program at one end: it sends `todo` bytes of its own stream, then
// its FIN, and hashes what comes until the peer's.
type End struct {
	c          Conn
	src        *rand.ChaCha8
	pending    []byte
	todo       int64
	sent, got  int64
	in, out    hash.Hash
	shut, eof  bool
	afterEOF   bool  // sends nothing before the peer has finished
	every      int64 // reads only so often, 0 always
	chunk      int
	silent     int64 // and not before this time
	nextRead   int64
	zeroWindow bool
	echo       bool // sends as much as came, and reads on only when that is written
}

func newEnd(c Conn, seed byte, todo int64) *End {
	return &End{c: c, src: rand.NewChaCha8([32]byte{seed}), todo: todo, in: sha256.New(), out: sha256.New(), chunk: 1 << 20}
}

// act does what it can now, and says when it wants to be called again
// besides for packets. `busy` if it did something.
func (e *End) act(now int64) (busy bool, again int64) {
	again = never
	if e.c.State() == Connecting {
		return false, never
	}
	for !e.afterEOF || e.eof {
		if len(e.pending) == 0 {
			n := min(e.todo-e.sent, 1<<16)
			if e.echo && !e.eof {
				n = min(n, e.got-e.sent)
			}
			if n == 0 {
				break
			}
			e.pending = make([]byte, n)
			e.src.Read(e.pending)
			e.out.Write(e.pending)
			e.sent += n
		}
		n := e.c.Write(e.pending)
		e.pending = e.pending[n:]
		if n == 0 {
			break
		}
		busy = true
	}
	if e.sent == e.todo && len(e.pending) == 0 && !e.shut && (!e.afterEOF || e.eof) {
		e.c.CloseWrite()
		e.shut, busy = true, true
	}
	if e.eof {
		return
	}
	if now < e.silent {
		return busy, e.silent
	}
	if now < e.nextRead {
		return busy, e.nextRead
	}
	for {
		if e.echo && e.got > e.sent-int64(len(e.pending)) {
			break
		}
		b := e.c.Read(e.chunk)
		if len(b) == 0 {
			break
		}
		busy = true
		e.in.Write(b)
		e.got += int64(len(b))
		if e.every > 0 {
			e.nextRead = now + e.every
			return busy, e.nextRead
		}
	}
	if s := e.c.State(); s != Open {
		// Data may have come with the FIN.
		if b := e.c.Read(e.chunk); len(b) > 0 {
			e.in.Write(b)
			e.got += int64(len(b))
			return true, never
		}
		e.eof, busy = true, true
	}
	return
}
