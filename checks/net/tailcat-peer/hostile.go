package main

import (
	"context"
	"fmt"
	"strings"
	"time"

	"github.com/tailscale/tailcat"
	"tailscale.com/tailcfg"
	"tailscale.com/types/key"
)

// hostile dials one odd address (by number), as a scanned code could hold,
// to see whether it is refused, times out or panics. One a process: a panic
// ends it.
func hostile(which string) {
	r := startRelay(false)
	k := key.NewNode()
	ci := tailcat.ConnInfo{ServerPublic: tailcat.NodePublic{NodePublic: k.Public()}, ServerDiscoPublic: tailcat.DiscoPublicForNode(k), PresharedKey: tailcat.NewPresharedKey()}
	ci.Region = append(ci.Region, r.region(portOf(r.tls.Listener.Addr())))
	b := raw(ci.Addr())
	zero := func(name string) { // zero the 32 bytes of a key
		i := strings.Index(string(b), "\x61"+name+"\x58\x20")
		clear(b[i+4 : i+36])
	}
	a := enc(b)
	switch which {
	case "absent-server":
	case "no-server-key":
		i := strings.Index(string(b), "\x61p\x58\x20")
		b = append(append([]byte{b[0] - 1}, b[1:i]...), b[i+36:]...)
		a = enc(b)
	case "zero-server-key":
		zero("p")
		a = enc(b)
	case "low-order-disco":
		zero("k")
		b[strings.Index(string(b), "\x61k\x58\x20")+4] = 1
		a = enc(b)
	case "no-nodes":
		ci.Region = []*tailcfg.DERPRegion{{RegionID: 1}}
		a = string(ci.Addr())
	case "port-out-of-range":
		ci.Region[0].Nodes[0].DERPPort = 1 << 20
		a = string(ci.Addr())
	default:
		panic("unknown case")
	}
	c := tailcat.NewClient(tailcat.Addr(a))
	c.Logf = logf
	ctx, cancel := context.WithTimeout(context.Background(), 4*time.Second)
	defer cancel()
	_, err := c.DialTCPPort(ctx, qrPort)
	fmt.Printf("%-18s %v\n", which, err)
}
