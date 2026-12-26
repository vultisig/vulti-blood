package main

import (
	"bytes"
	"fmt"
	"runtime"
	"time"

	"gvisor.dev/gvisor/pkg/tcpip"
)

func now(start time.Time) int64 { return int64(time.Since(start)) }

// real moves 16 MiB each way in real time, without faults but for the relay's
// 32 places in the second run, against gVisor with its own clock.
func real() bool {
	ok := true
	for _, pair := range []string{"bg", "gb"} {
		for _, f := range []Faults{{Delay: 1}, {Delay: 5, Queue: 32, PerMs: 10, Loss: 5}} {
			var a, b Host
			if pair == "bg" {
				a, b = newBlood(addrA, 1<<20, 1<<20), newGvisor(addrB, false)
			} else {
				a, b = newGvisor(addrA, false), newBlood(addrB, 1<<20, 1<<20)
			}
			const size = 16 << 20
			begin := time.Now()
			n := newNet(a, b, f, 1)
			n.now = now(begin)
			b.Listen(80)
			x := newEnd(a.Dial(n.now, addrB, 80), 1, size)
			var y *End
			for time.Since(begin) < 90*time.Second {
				n.now = now(begin)
				n.step()
				if y == nil {
					if c := b.Accept(n.now, 80); c != nil {
						y = newEnd(c, 2, size)
					}
				}
				busy, _ := x.act(n.now)
				if y != nil {
					b2, _ := y.act(n.now)
					busy = busy || b2
					if x.eof && y.eof {
						break
					}
				}
				if !busy {
					time.Sleep(50 * time.Microsecond)
				}
			}
			good := y != nil && x.got == size && y.got == size && bytes.Equal(x.in.Sum(nil), y.out.Sum(nil)) && bytes.Equal(y.in.Sum(nil), x.out.Sum(nil))
			fmt.Printf("real %s delay %d ms queue %d: 16 MiB each way in %.2f s, %d packets, %d lost: %v\n", pair, f.Delay, f.Queue, time.Since(begin).Seconds(), n.ab.sent+n.ba.sent, n.ab.dropped+n.ba.dropped, good)
			ok = ok && good
			a.Close()
			b.Close()
		}
	}
	return ok
}

// bench is tool.blood's `bench` with gVisor at both ends: one way, 64 KiB at a
// time, every packet handed on at once.
func bench(size int64, procs int) bool {
	runtime.GOMAXPROCS(procs)
	a, b := newGvisor(addrA, false), newGvisor(addrB, false)
	b.Listen(80)
	chunk := make([]byte, 65536)
	w := bytes.NewBuffer(make([]byte, 0, 1<<20))
	begin := time.Now()
	x := a.Dial(0, addrB, 80).(*gvisorConn)
	var y *gvisorConn
	var sent, got int64
	n := 0
	move := func(from, to *gvisorHost) bool {
		some := false
		for {
			p := from.ep.Read()
			if p == nil {
				return some
			}
			n++
			some = true
			v := p.ToView()
			p.DecRef()
			to.Receive(0, [][]byte{v.AsSlice()})
			v.Release()
		}
	}
	for got < size {
		busy := false
		for sent < size {
			k := x.Write(chunk[:min(65536, size-sent)])
			sent += int64(k)
			if k == 0 {
				break
			}
			busy = true
		}
		busy = move(a, b) || busy
		if y == nil {
			if c := b.Accept(0, 80); c != nil {
				y = c.(*gvisorConn)
			}
		}
		if y != nil {
			for {
				w.Reset()
				r, err := y.ep.Read(w, rdOpts)
				if err != nil {
					break
				}
				got += int64(r.Count)
				busy = true
			}
		}
		busy = move(b, a) || busy
		if !busy {
			runtime.Gosched()
		}
	}
	d := time.Since(begin)
	fmt.Printf("gvisor-gvisor %d bytes %d packets %d ns %d KB/s GOMAXPROCS %d\n", size, n, d.Nanoseconds(), size*1000/(d.Microseconds()+1), procs)
	return true
}

var rdOpts = tcpip.ReadOptions{}
