package main

import (
	"bytes"
	"fmt"
	"math/rand/v2"
	"runtime"
	"strings"
	"time"
)

// how a side reads: `slow` bytes every `every` ms, or nothing for `silent` ms.
type reader struct {
	chunk         int
	every, silent int64
}

type scenario struct {
	name   string
	a, b   int64 // bytes from the dialling side and to it
	f      Faults
	ra, rb reader
	half   bool // the other side begins when the first has finished
	small  uint64
	echo   bool
}

func scenarios() (out []scenario) {
	const M = 1 << 20
	for _, d := range []int64{1, 50, 200} {
		out = append(out, scenario{name: fmt.Sprintf("clean-1M-%dms", d), a: M, b: M, f: Faults{Delay: d}})
		out = append(out, scenario{name: fmt.Sprintf("clean-16M-%dms", d), a: 16 * M, b: 16 * M, f: Faults{Delay: d}})
		out = append(out, scenario{name: fmt.Sprintf("relay32-1M-%dms", d), a: M, b: M, f: Faults{Delay: d, Queue: 32, PerMs: 10}})
		out = append(out, scenario{name: fmt.Sprintf("relay32-16M-%dms", d), a: 16 * M, b: 16 * M, f: Faults{Delay: d, Queue: 32, PerMs: 10}})
		for _, loss := range []int{10, 50, 200} {
			out = append(out, scenario{name: fmt.Sprintf("loss%d-1M-%dms", loss/10, d), a: M, b: M, f: Faults{Delay: d, Loss: loss, Twice: 20, Late: 50}})
		}
		out = append(out, scenario{name: fmt.Sprintf("loss1-16M-%dms", d), a: 16 * M, b: 16 * M, f: Faults{Delay: d, Loss: 10, Twice: 20, Late: 50}})
		out = append(out, scenario{name: fmt.Sprintf("order-1M-%dms", d), a: M, b: M, f: Faults{Delay: d, Twice: 100, Late: 200}})
	}
	out = append(out, scenario{name: "loss5-16M-1ms", a: 16 * M, b: 16 * M, f: Faults{Delay: 1, Loss: 50, Twice: 20, Late: 50}})
	out = append(out, scenario{name: "loss20-16M-1ms", a: 16 * M, b: 16 * M, f: Faults{Delay: 1, Loss: 200, Twice: 20, Late: 50}})
	// The listener does not read while it cannot write, and the dialler reads nothing for 5 s: both windows shut, and both
	// sides probe. Then all of it must go on.
	for _, f := range []Faults{{Delay: 1}, {Delay: 1, Queue: 32, PerMs: 10}, {Delay: 1, Loss: 10, Twice: 20, Late: 50}} {
		n := fmt.Sprintf("echo-both-shut-loss%d-queue%d", f.Loss/10, f.Queue)
		out = append(out, scenario{name: n, a: 24 * M, b: 24 * M, f: f, echo: true, ra: reader{silent: 5000}})
	}
	for _, f := range []Faults{{Delay: 1}, {Delay: 50, Loss: 50, Twice: 20, Late: 50}} {
		n := fmt.Sprintf("-%dms-loss%d", f.Delay, f.Loss/10)
		out = append(out, scenario{name: "half-dialler-first" + n, a: M, b: M, half: true, f: f})
		out = append(out, scenario{name: "only-out" + n, a: M, f: f})
		out = append(out, scenario{name: "only-back" + n, b: M, f: f})
		out = append(out, scenario{name: "nothing" + n, f: f})
		out = append(out, scenario{name: "slow-reader-out" + n, a: 3 * M, b: 1000, f: f, rb: reader{chunk: 20000, every: 20}})
		out = append(out, scenario{name: "slow-reader-back" + n, a: 1000, b: 3 * M, f: f, ra: reader{chunk: 20000, every: 20}})
		out = append(out, scenario{name: "silent-30s-out" + n, a: 16 * M, b: 1000, f: f, rb: reader{silent: 30000}})
		out = append(out, scenario{name: "silent-30s-back" + n, a: 1000, b: 16 * M, f: f, ra: reader{silent: 30000}})
		out = append(out, scenario{name: "silent-5min-out" + n, a: 16 * M, b: 1000, f: f, rb: reader{silent: 300000}})
		out = append(out, scenario{name: "silent-5min-back" + n, a: 1000, b: 16 * M, f: f, ra: reader{silent: 300000}})
		out = append(out, scenario{name: "tiny-buffers" + n, a: M, b: M, f: f, small: 4096})
		out = append(out, scenario{name: "tiny-buffers-slow" + n, a: 200000, b: 200000, f: f, small: 4096, ra: reader{chunk: 1000, every: 7}, rb: reader{chunk: 1500, every: 11}})
	}
	return
}

func hostPair(pair string, small uint64) (Host, Host) {
	mk := func(k byte, addr [16]byte) Host {
		if k == 'g' {
			return newGvisor(addr, true)
		}
		size := uint64(1 << 20)
		if small > 0 {
			size = small
		}
		return newBlood(addr, size, size)
	}
	return mk(pair[0], addrA), mk(pair[1], addrB)
}

func apply(e *End, r reader) {
	if r.chunk > 0 {
		e.chunk = r.chunk
	}
	e.every, e.silent = r.every*ms, r.silent*ms+1000*ms
	if r.silent == 0 {
		e.silent = 0
	}
}

type result struct {
	ok, late      bool
	why           string
	took          int64
	sent, dropped int
	real          time.Duration
}

func run(pair string, s scenario, seed uint64) (res result) {
	began := time.Now()
	a, b := hostPair(pair, s.small)
	n := newNet(a, b, s.f, seed)
	b.Listen(47823)
	start := n.now
	x := newEnd(a.Dial(n.now, addrB, 47823), 1, s.a)
	apply(x, s.ra)
	var y *End
	limit := start + 6*3600*1000*ms
	for n.now < limit {
		n.step()
		if y == nil {
			if c := b.Accept(n.now, 47823); c != nil {
				y = newEnd(c, 2, s.b)
				y.afterEOF = s.half
				if s.echo {
					y.echo, y.chunk = true, 32<<10
				}
				apply(y, s.rb)
			}
		}
		busy, until := x.act(n.now)
		if y != nil {
			b2, u2 := y.act(n.now)
			busy, until = busy || b2, min(until, u2)
		}
		if busy {
			continue // and send it at the same moment
		}
		if y != nil && x.eof && y.eof && x.c.State() != Open && x.c.State() != PeerFinished && y.c.State() != Open && y.c.State() != PeerFinished {
			break
		}
		if !n.advance(until) {
			break
		}
	}
	res = result{took: (n.now - start) / ms, sent: n.ab.sent + n.ba.sent, dropped: n.ab.dropped + n.ba.dropped, real: time.Since(began)}
	switch {
	case y == nil:
		res.why = fmt.Sprint("never accepted; the dial is ", x.c.State())
	case n.ab.tooLong+n.ba.tooLong > 0:
		res.why = "a packet over 1280 bytes"
	case x.got != s.b || y.got != s.a:
		res.why = fmt.Sprintf("got %d of %d and %d of %d; %v, %v", y.got, s.a, x.got, s.b, x.c.State(), y.c.State())
	case !bytes.Equal(x.in.Sum(nil), y.out.Sum(nil)) || !bytes.Equal(y.in.Sum(nil), x.out.Sum(nil)):
		res.why = "SHA-256 differs"
	case x.c.State() == Closed && y.c.State() == Reset || x.c.State() == Reset && y.c.State() == Closed:
		// All arrived, with both FINs; only the ACK of the last one was lost, again and again, until the other's 5 s
		// of TIME-WAIT were over.
		res.ok, res.late = true, true
	case x.c.State() != Closed || y.c.State() != Closed:
		res.why = fmt.Sprint("ended ", x.c.State(), " and ", y.c.State())
	default:
		res.ok = true
	}
	a.Close()
	b.Close()
	return
}

// network runs every scenario with each pair: b is Blood, g gVisor, the
// first dials.
func network(seed uint64, only string) bool {
	runtime.GOMAXPROCS(1)
	pairs := []string{"bg", "gb", "bb", "gg"}
	if p, rest, found := strings.Cut(only, ":"); found {
		pairs, only = []string{p}, rest
	}
	good, all := map[string]int{}, map[string]int{}
	fmt.Printf("seed %d; virtual seconds (packets sent/lost)\n%-28s", seed, "")
	for _, p := range pairs {
		fmt.Printf("%26s", p)
	}
	fmt.Println()
	for _, s := range scenarios() {
		if !strings.Contains(s.name, only) {
			continue
		}
		fmt.Printf("%-28s", s.name)
		bad := ""
		for _, p := range pairs {
			r := run(p, s, seed)
			all[p]++
			mark := "FAILED"
			if r.ok {
				good[p]++
				mark = ""
				if r.late {
					mark = "late reset "
				}
			} else {
				bad += fmt.Sprintf("    %s: %s\n", p, r.why)
			}
			fmt.Printf("%26s", fmt.Sprintf("%s%.1f (%d/%d)", mark, float64(r.took)/1000, r.sent, r.dropped))
		}
		fmt.Println()
		fmt.Print(bad)
	}
	ok := true
	for _, p := range pairs {
		fmt.Printf("%s: %d of %d\n", p, good[p], all[p])
		// gVisor with itself is only there to compare.
		ok = ok && (p == "gg" || good[p] == all[p])
	}
	return ok
}

// many opens n connections, up to 50 at once, each with a question and an
// answer of some bytes, in a network that loses 1 %.
func many(seed uint64, total int) bool {
	runtime.GOMAXPROCS(1)
	ok := true
	for _, pair := range []string{"bg", "gb", "bb", "gg"} {
		a, b := hostPair(pair, 0)
		n := newNet(a, b, Faults{Delay: 5, Loss: 10, Twice: 10, Late: 20}, seed)
		r := rand.New(rand.NewPCG(seed, 9))
		b.Listen(80)
		type job struct {
			x, y *End
		}
		var live []*job
		byPort := map[uint16]*End{}
		_ = byPort
		var servers []*End
		opened, done, wrong := 0, 0, 0
		start := n.now
		var most uint64
		for done+wrong < total && n.now < start+24*3600*1000*ms {
			n.step()
			busy, until := false, never
			for len(live) < 50 && opened < total {
				q := int64(1 + r.IntN(3000))
				live = append(live, &job{x: newEnd(a.Dial(n.now, addrB, 80), 3, q)})
				opened++
				busy = true
			}
			for c := b.Accept(n.now, 80); c != nil; c = b.Accept(n.now, 80) {
				y := newEnd(c, 4, int64(1+r.IntN(3000)))
				y.afterEOF = true
				servers = append(servers, y)
				busy = true
			}
			keep := live[:0]
			for _, j := range live {
				b1, u := j.x.act(n.now)
				busy, until = busy || b1, min(until, u)
				if j.x.eof && j.x.c.State() != Open && j.x.c.State() != PeerFinished {
					// The answer is right if it is the beginning of stream 4.
					e := newEnd(nil, 4, j.x.got)
					check := e.hashOf(j.x.got)
					if j.x.c.State() == Closed && j.x.got > 0 && bytes.Equal(check, j.x.in.Sum(nil)) {
						done++
					} else {
						wrong++
						fmt.Println(pair, "wrong:", j.x.c.State(), j.x.got)
					}
					j.x.c.Release()
					continue
				}
				keep = append(keep, j)
			}
			live = keep
			ks := servers[:0]
			for _, y := range servers {
				b1, u := y.act(n.now)
				busy, until = busy || b1, min(until, u)
				if s := y.c.State(); y.eof && y.shut && s != Open && s != PeerFinished {
					e := newEnd(nil, 3, 0)
					if !bytes.Equal(e.hashOf(y.got), y.in.Sum(nil)) || s != Closed {
						wrong++
						fmt.Println(pair, "wrong at the server:", s, y.got)
					}
					y.c.Release()
					continue
				}
				ks = append(ks, y)
			}
			servers = ks
			if h, is := b.(*bloodHost); is && opened%64 == 0 {
				most = max(most, h.Memory())
			}
			if busy {
				continue
			}
			if !n.advance(until) {
				break
			}
		}
		// What is left after the last TIME-WAIT.
		left := ""
		for end := n.now + 70000*ms; n.now < end; {
			n.step()
			for i, y := range servers {
				if y != nil {
					y.act(n.now)
					if y.eof && y.shut {
						y.c.Release()
						servers[i] = nil
					}
				}
			}
			if !n.advance(end) {
				break
			}
		}
		for i, h := range []Host{a, b} {
			if x, is := h.(*bloodHost); is {
				m := x.Memory()
				left += fmt.Sprintf(" %c left %d bytes;", "ab"[i], m)
				ok = ok && m == 0
			}
		}
		fmt.Printf("many %s seed %d: %d of %d right, %d wrong, %d packets, %d lost, %.1f virtual s; most at the listener %d bytes;%s\n",
			pair, seed, done, total, wrong, n.ab.sent+n.ba.sent, n.ab.dropped+n.ba.dropped, float64(n.now-start)/1e9, most, left)
		ok = ok && done == total && wrong == 0
		a.Close()
		b.Close()
	}
	return ok
}

// hashOf is the SHA-256 of the first n bytes of this end's stream.
func (e *End) hashOf(n int64) []byte {
	b := make([]byte, 1<<16)
	for n > 0 {
		e.src.Read(b)
		k := min(n, int64(len(b)))
		e.out.Write(b[:k])
		n -= k
	}
	return e.out.Sum(nil)
}
