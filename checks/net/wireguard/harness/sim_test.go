package wireguard

import (
	"encoding/binary"
	"encoding/hex"
	"flag"
	"fmt"
	"math/rand/v2"
	"net"
	"net/netip"
	"os"
	"testing"
	"testing/synctest"
	"time"

	"github.com/tailscale/wireguard-go/conn"
	"github.com/tailscale/wireguard-go/device"
	"github.com/tailscale/wireguard-go/tun"
)

var (
	peerPath = flag.String("peer", "", "the Blood program")
	seed     = flag.Uint64("seed", 1, "")
	rounds   = flag.Int("rounds", 20000, "")
	quiet    = device.NewLogger(device.LogLevelSilent, "")
)

func say(f string, a ...any) { fmt.Printf(f+"\n", a...) }

func setup(t *testing.T) (*rand.Rand, *blood) {
	b := startBlood(*peerPath)
	t.Cleanup(func() {
		if err := b.stop(); err != nil && !t.Failed() {
			t.Error("the Blood program: ", err)
		}
	})
	var n uint64
	for _, c := range t.Name() {
		n = n*31 + uint64(c)
	}
	return rand.New(rand.NewPCG(*seed, n)), b
}

func pick(r *rand.Rand, xs ...int) int { return xs[r.IntN(len(xs))] }

func randBytes(r *rand.Rand, n int) []byte {
	b := make([]byte, n)
	for i := range b {
		b[i] = byte(r.Uint32())
	}
	return b
}

func randKey(r *rand.Rand) (k [32]byte) {
	copy(k[:], randBytes(r, 32))
	k[0] &= 248
	k[31] = k[31]&127 | 64
	return
}

// goodPacket is an IP packet of n bytes that carries id where the device does not look.
func goodPacket(r *rand.Rand, n int, id uint64) []byte {
	p := randBytes(r, n)
	if n < 40 || r.IntN(2) == 0 {
		p[0] = 0x45
		binary.BigEndian.PutUint16(p[2:], uint16(n))
		binary.LittleEndian.PutUint64(p[4:], id)
		copy(p[12:], []byte{10, 0, 0, 1, 10, 0, 0, 2})
	} else {
		p[0] = 0x60
		binary.BigEndian.PutUint16(p[4:], uint16(n-40))
		binary.LittleEndian.PutUint64(p[8:], id)
		p[24] = 0xfd
	}
	return p
}

func packetID(p []byte) uint64 {
	if p[0]>>4 == 4 {
		return binary.LittleEndian.Uint64(p[4:])
	}
	return binary.LittleEndian.Uint64(p[8:])
}

// ---- wireguard-go's two ends, in memory

type memTun struct {
	out    chan []byte // to the peer
	in     chan []byte // from the peer
	events chan tun.Event
	done   chan struct{}
}

func newTun() *memTun {
	return &memTun{make(chan []byte, 4096), make(chan []byte, 4096), make(chan tun.Event, 1), make(chan struct{})}
}
func (t *memTun) File() *os.File { return nil }
func (t *memTun) Read(slab []byte, ps []tun.ReadPacket) (int, error) {
	select {
	case <-t.done:
		return 0, os.ErrClosed
	case p := <-t.out:
		ps[0] = tun.ReadPacket{Offset: tun.ReadPacketSpacing, Size: copy(slab[tun.ReadPacketSpacing:], p)}
		return 1, nil
	}
}
func (t *memTun) Write(bufs [][]byte, off int) (int, error) {
	for _, b := range bufs {
		t.in <- append([]byte(nil), b[off:]...)
	}
	return len(bufs), nil
}
func (t *memTun) MTU() (int, error)        { return 1280, nil }
func (t *memTun) Name() (string, error)    { return "mem", nil }
func (t *memTun) Events() <-chan tun.Event { return t.events }
func (t *memTun) Close() error             { close(t.done); close(t.events); return nil }
func (t *memTun) BatchSize() int           { return 1 }

type stamped struct {
	at time.Time
	d  []byte
}

type memBind struct {
	in   chan []byte
	out  chan stamped
	poke chan struct{}
	done chan struct{}
}

type end struct{}

func (end) ClearSrc()           {}
func (end) SrcToString() string { return "" }
func (end) DstToString() string { return "peer" }
func (end) DstToBytes() []byte  { return []byte{1} }
func (end) DstIP() netip.Addr   { return netip.AddrFrom4([4]byte{127, 0, 0, 1}) }
func (end) SrcIP() netip.Addr   { return netip.Addr{} }

func newBind() *memBind {
	return &memBind{in: make(chan []byte, 4096), out: make(chan stamped, 4096), poke: make(chan struct{}, 1)}
}
func (b *memBind) Open(uint16) ([]conn.ReceiveFunc, uint16, error) {
	done := make(chan struct{})
	b.done = done
	return []conn.ReceiveFunc{func(slab []byte, ps []conn.ReceivedPacket) (int, error) {
		select {
		case <-done:
			return 0, net.ErrClosed
		case d := <-b.in:
			ps[0] = conn.ReceivedPacket{Size: copy(slab, d), Endpoint: end{}}
			return 1, nil
		}
	}}, 1, nil
}
func (b *memBind) Close() error {
	if b.done != nil {
		close(b.done)
		b.done = nil
	}
	return nil
}
func (b *memBind) SetMark(uint32) error { return nil }
func (b *memBind) BatchSize() int       { return 1 }
func (b *memBind) Send(bufs [][]byte, _ conn.Endpoint, off int) error {
	for _, d := range bufs {
		b.out <- stamped{time.Now(), append([]byte(nil), d[off:]...)}
	}
	select {
	case b.poke <- struct{}{}:
	default:
	}
	return nil
}
func (b *memBind) ParseEndpoint(string) (conn.Endpoint, error) { return end{}, nil }

// ---- the two kinds of party

type party interface {
	send(p []byte)
	receive(d []byte)
	tick()
	next() (time.Time, bool)
	poked() <-chan struct{}
	take() (out []stamped, inner [][]byte)
	close()
}

type goParty struct {
	dev *device.Device
	tun *memTun
	net *memBind
}

func newGo(private, public, psk [32]byte, hybrid bool) *goParty {
	g := &goParty{tun: newTun(), net: newBind()}
	g.dev = device.NewDevice(g.tun, g.net, quiet)
	must(g.dev.IpcSet(fmt.Sprintf("private_key=%s\nreplace_peers=true\npublic_key=%s\npreshared_key=%s\nhybrid=%v\nendpoint=1.2.3.4:5\nallowed_ip=0.0.0.0/0\nallowed_ip=::/0\n",
		hex.EncodeToString(private[:]), hex.EncodeToString(public[:]), hex.EncodeToString(psk[:]), hybrid)))
	must(g.dev.Up())
	synctest.Wait()
	return g
}
func (g *goParty) send(p []byte)           { g.tun.out <- p; synctest.Wait() }
func (g *goParty) receive(d []byte)        { g.net.in <- d; synctest.Wait() }
func (g *goParty) tick()                   {}
func (g *goParty) next() (time.Time, bool) { return time.Time{}, false }
func (g *goParty) poked() <-chan struct{}  { return g.net.poke }
func (g *goParty) close()                  { g.dev.Close() }
func (g *goParty) take() (out []stamped, inner [][]byte) {
	synctest.Wait()
	for {
		select {
		case d := <-g.net.out:
			out = append(out, d)
		case p := <-g.tun.in:
			inner = append(inner, p)
		default:
			return
		}
	}
}

type bloodParty struct {
	b     *blood
	slot  int
	start time.Time
	out   []stamped
	inner [][]byte
	due   uint64
	up    bool
}

func newBlood(b *blood, start time.Time, private, public, psk [32]byte) *bloodParty {
	return &bloodParty{b: b, slot: b.tunnel(private, public, psk), start: start, due: never}
}
func (p *bloodParty) ms() uint64 { return uint64(time.Since(p.start).Milliseconds()) }
func (p *bloodParty) do(op int, d []byte) {
	now := p.ms()
	r := p.b.drive(p.slot, op, now, time.Now().UnixNano(), nil, d)
	for _, o := range r.out {
		p.out = append(p.out, stamped{time.Now(), o})
	}
	p.inner = append(p.inner, r.inner...)
	p.due, p.up = r.next, r.up
	if op == opPoll && p.due <= now {
		panic("the Blood's timer stands still")
	}
}
func (p *bloodParty) send(d []byte)    { p.do(opSend, d) }
func (p *bloodParty) receive(d []byte) { p.do(opReceive, d) }
func (p *bloodParty) tick() {
	if p.due <= p.ms() {
		p.do(opPoll, nil)
	}
}
func (p *bloodParty) next() (time.Time, bool) {
	return p.start.Add(time.Duration(min(p.due, 1<<40)) * time.Millisecond), p.due != never
}
func (p *bloodParty) poked() <-chan struct{} { return nil }
func (p *bloodParty) close()                 {}
func (p *bloodParty) take() (out []stamped, inner [][]byte) {
	out, inner = p.out, p.inner
	p.out, p.inner = nil, nil
	return
}

// ---- the network between them

type flight struct {
	at time.Time
	to int
	d  []byte
}

type event struct {
	at   time.Duration
	from int
	kind byte
	size int
}

type world struct {
	r     *rand.Rand
	start time.Time
	p     [2]party
	air   []flight
	sent  [2]map[uint64][]byte // by side
	got   [2]map[uint64]bool   // by receiving side
	ids   uint64
	trace []event
	fail  string
	// The network's faults, in a thousand.
	drop, dup, corrupt, junk int
	delay                    func() time.Duration
	lost, duped, broken      int
	kinds                    [2][5]int
}

func newWorld(r *rand.Rand, start time.Time, a, b party) *world {
	w := &world{r: r, start: start, p: [2]party{a, b}, delay: func() time.Duration { return time.Millisecond }}
	for i := range w.p {
		w.sent[i], w.got[i] = map[uint64][]byte{}, map[uint64]bool{}
	}
	return w
}

func (w *world) app(from, size int) {
	w.ids++
	p := goodPacket(w.r, size, w.ids)
	w.sent[from][w.ids] = p
	w.p[from].send(append([]byte(nil), p...))
	w.collect()
}

func (w *world) collect() {
	for i, p := range w.p {
		out, inner := p.take()
		for _, x := range inner {
			id := packetID(x)
			if want, ok := w.sent[1-i][id]; !ok || string(want) != string(x) {
				w.fail = "an inner packet that was not sent"
			} else if w.got[i][id] {
				w.fail = "an inner packet twice"
			}
			w.got[i][id] = true
		}
		for _, o := range out {
			kind := o.d[0]
			w.kinds[i][kind]++
			w.trace = append(w.trace, event{o.at.Sub(w.start), i, kind, len(o.d)})
			n := 1
			if w.r.IntN(1000) < w.drop {
				n = 0
				w.lost++
			} else if w.r.IntN(1000) < w.dup {
				n = 2
				w.duped++
			}
			for ; n > 0; n-- {
				d := append([]byte(nil), o.d...)
				if w.r.IntN(1000) < w.corrupt {
					d[w.r.IntN(len(d))] ^= byte(1 + w.r.IntN(255))
					w.broken++
				}
				w.air = append(w.air, flight{o.at.Add(w.delay()), 1 - i, d})
			}
			if w.r.IntN(1000) < w.junk {
				d := randBytes(w.r, w.r.IntN(200))
				if len(d) > 4 {
					copy(d, []byte{byte(w.r.IntN(6)), 0, 0, 0})
				}
				w.air = append(w.air, flight{o.at.Add(w.delay()), w.r.IntN(2), d})
			}
		}
	}
}

// run lets the world go on until then.
func (w *world) run(until time.Time) {
	for {
		w.collect()
		for i := 0; i < len(w.air); i++ {
			if f := w.air[i]; !f.at.After(time.Now()) {
				w.air = append(w.air[:i:i], w.air[i+1:]...)
				w.p[f.to].receive(f.d)
				w.collect()
				i = -1
			}
		}
		w.p[0].tick()
		w.p[1].tick()
		w.collect()
		if !time.Now().Before(until) {
			return
		}
		wake := until
		for _, f := range w.air {
			if f.at.Before(wake) {
				wake = f.at
			}
		}
		for _, p := range w.p {
			if at, ok := p.next(); ok && at.Before(wake) {
				wake = at
			}
		}
		tm := time.NewTimer(time.Until(wake))
		select {
		case <-tm.C:
		case <-w.p[0].poked():
		case <-w.p[1].poked():
		}
		tm.Stop()
	}
}

func (w *world) wait(d time.Duration) { w.run(time.Now().Add(d)) }

func (w *world) close() {
	w.p[0].close()
	w.p[1].close()
}
