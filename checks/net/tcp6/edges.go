package main

import (
	"fmt"
	"runtime"

	"gvisor.dev/gvisor/pkg/tcpip"
)

// edges tries what a transfer does not: a port nobody listens on, either side
// breaking off, a peer that vanishes, and a connection idle for five hours
// that gVisor's keepalive (after two) finds alive.
func edges() bool {
	runtime.GOMAXPROCS(1)
	good, all := 0, 0
	say := func(pair, what string, ok bool, detail string) {
		all++
		if ok {
			good++
			detail = ""
		}
		fmt.Printf("%s %-46s %v %s\n", pair, what, ok, detail)
	}
	for _, pair := range []string{"bg", "gb", "bb"} {
		open := func(f Faults) (*Net, Conn, Conn) {
			a, b := hostPair(pair, 0)
			n := newNet(a, b, f, 1)
			b.Listen(80)
			x := a.Dial(n.now, addrB, 80)
			var y Conn
			for y == nil || x.State() == Connecting || y.State() == Connecting {
				n.step()
				if y == nil {
					y = b.Accept(n.now, 80)
				}
				n.advance(n.now + ms)
			}
			return n, x, y
		}
		pass := func(n *Net, d int64) {
			for end := n.now + d*ms; ; {
				n.step()
				if n.now >= end || !n.advance(end) {
					return
				}
			}
		}
		end := func(n *Net) { n.a.Close(); n.b.Close() }

		a, b := hostPair(pair, 0)
		n := newNet(a, b, Faults{Delay: 10}, 1)
		x := a.Dial(n.now, addrB, 81)
		pass(n, 100)
		say(pair, "nobody listens: refused", x.State() == Refused, x.State().String())
		x = a.Dial(n.now, addrB, 81)
		n.ab.f.Loss = 1000
		pass(n, 1000*1000)
		say(pair, "nobody is there: timed out", x.State() == TimedOut, x.State().String())
		end(n)

		n, x, y := open(Faults{Delay: 10})
		x.Write(make([]byte, 50000))
		pass(n, 15)
		brk(x)
		pass(n, 100)
		y.Read(1 << 20)
		say(pair, "the dialler breaks off: reset at the other", y.State() == Reset, y.State().String())
		end(n)

		n, x, y = open(Faults{Delay: 10})
		x.Write(make([]byte, 50000))
		pass(n, 15)
		brk(y)
		pass(n, 100)
		x.Read(1 << 20)
		say(pair, "the listener breaks off: reset at the other", x.State() == Reset, x.State().String())
		end(n)

		n, x, y = open(Faults{Delay: 10})
		n.ab.f.Loss, n.ba.f.Loss = 1000, 1000
		x.Write([]byte("anyone?"))
		pass(n, 4*3600*1000)
		x.Read(1)
		say(pair, "the peer vanishes: timed out", x.State() == TimedOut, x.State().String())
		end(n)

		n, x, y = open(Faults{Delay: 10})
		for _, c := range []Conn{x, y} {
			if g, is := c.(*gvisorConn); is {
				g.ep.SocketOptions().SetKeepAlive(true)
			}
		}
		before := n.ab.sent + n.ba.sent
		pass(n, 5*3600*1000)
		probes := n.ab.sent + n.ba.sent - before
		x.Write([]byte("hello"))
		y.Write([]byte("and you"))
		pass(n, 100)
		p, q := string(y.Read(99)), string(x.Read(99))
		say(pair, fmt.Sprintf("idle for 5 h (%d packets), then used", probes), p == "hello" && q == "and you" && (pair == "bb") == (probes == 0), fmt.Sprintf("%q %q %v %v", p, q, x.State(), y.State()))
		// Small writes, each one answered before the next: no Nagle, no delayed ACK in the way.
		start := n.now
		for range 100 {
			x.Write([]byte("q"))
			pass(n, 10)
			y.Read(9)
			y.Write([]byte("a"))
			pass(n, 10)
			x.Read(9)
		}
		// One write in two pieces: the second does not wait for the first's ACK.
		x.Write([]byte("one"))
		n.step()
		x.Write([]byte("two"))
		pass(n, 10)
		got := string(y.Read(9))
		say(pair, fmt.Sprintf("100 questions in %d ms, a second small write", (n.now-start)/ms), got == "onetwo", got)
		end(n)
	}
	fmt.Printf("edges: %d of %d\n", good, all)
	return good == all
}

func brk(c Conn) {
	switch c := c.(type) {
	case *bloodConn:
		c.Abort()
	case *gvisorConn:
		c.ep.SocketOptions().SetLinger(tcpip.LingerOption{Enabled: true})
		c.ep.Abort()
	}
}
