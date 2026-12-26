package main

import (
	"fmt"
	"time"

	"github.com/tailscale/tailcat"
	"go4.org/mem"
	"tailscale.com/derp"
	"tailscale.com/disco"
	"tailscale.com/types/key"
)

// stranger shows what a server with no allowlist gives to someone who knows
// only its node public key (as a relay's operator does), not the pre-shared
// key: n fresh keys say meow, and the first counts what it is sent.
func stranger(n int) {
	r := startRelay(false)
	s := newServer(r.regionFor(true))
	ci, err := tailcat.ParseAddr(s.TailcatAddr())
	check(err)
	srv := ci.ServerPublic.NodePublic // all a stranger here uses
	dk := key.NewDisco()
	first := newMini(key.NewNode(), portOf(r.tap.Addr()))
	meowed, cmm := 0, 0
	seen := make(chan struct{}, 1)
	go func() {
		for {
			msg, err := first.dc.Recv()
			if err != nil {
				return
			}
			p, ok := msg.(derp.ReceivedPacket)
			if !ok {
				continue
			}
			if tailcat.IsMeowedPacket(p.Data) {
				meowed++
			} else if src, ok := disco.Source(p.Data); ok {
				shared := dk.Shared(key.DiscoPublicFromRaw32(mem.B(src))) // k comes with the packet
				if plain, ok := shared.Open(p.Data[6+32:]); ok {
					if m, err := disco.Parse(plain); err == nil {
						if c, ok := m.(*disco.CallMeMaybe); ok {
							if cmm++; cmm == 1 {
								fmt.Printf("stranger: sent the server's %d UDP endpoint(s), loopback=%v\n", len(c.MyNumber), c.MyNumber[0].Addr().IsLoopback())
								seen <- struct{}{}
							}
						}
					}
				}
			}
		}
	}()
	for got := false; !got; {
		check(first.dc.Send(srv, tailcat.EncodeMeowPing(first.priv.Public(), dk.Public())))
		select {
		case <-seen:
			got = true
		case <-time.After(time.Second):
		}
	}
	for range n - 1 {
		m := newMini(key.NewNode(), portOf(r.tap.Addr()))
		check(m.dc.Send(srv, tailcat.EncodeMeowPing(m.priv.Public(), key.NewDisco().Public())))
		time.Sleep(20 * time.Millisecond)
		m.dc.Close()
	}
	time.Sleep(time.Second)
	fmt.Printf("stranger: %d keys said meow and left; the server now has %d peers; the first got meowed %d, call-me-maybe %d\n", n, len(s.Status().Peer), meowed, cmm)
	netdev()
}
