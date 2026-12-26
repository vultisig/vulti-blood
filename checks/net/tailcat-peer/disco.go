package main

import (
	"encoding/hex"
	"fmt"
	"net/netip"

	"go4.org/mem"
	"tailscale.com/disco"
	"tailscale.com/net/stun"
	"tailscale.com/types/key"
)

func fixedDisco(b byte) key.DiscoPrivate {
	raw := fixedKey(b).Raw32()
	return key.DiscoPrivateFromRaw32(mem.B(raw[:]))
}

// inBox is a message as it is in the box: for what Go's own types do not make.
type inBox []byte

func (r inBox) AppendMarshal(b []byte) []byte { return append(b, r...) }

// discoVectors prints packets Tailscale's code makes from the test key 0x33 to 0x44: name and bytes. The nonces are new each time.
func discoVectors() {
	from, to := fixedDisco(0x33), fixedDisco(0x44).Public()
	tx := [12]byte{1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12}
	node := fixedKey(0x55).Public()
	v4, v6 := netip.MustParseAddrPort("192.0.2.7:41641"), netip.MustParseAddrPort("[2001:db8::7]:3478")
	for _, m := range []struct {
		name string
		m    disco.Message
	}{
		{"ping", &disco.Ping{TxID: tx, NodeKey: node}},
		{"ping without a key", &disco.Ping{TxID: tx}},
		{"ping, 100 bytes more", &disco.Ping{TxID: tx, NodeKey: node, Padding: 100}},
		{"pong 4", &disco.Pong{TxID: tx, Src: v4}},
		{"pong 6", &disco.Pong{TxID: tx, Src: v6}},
		{"call me", &disco.CallMeMaybe{MyNumber: []netip.AddrPort{v4, v6}}},
		{"call me, nowhere", &disco.CallMeMaybe{}},
		{"call me, cut", inBox(append([]byte{3, 0}, make([]byte, 19)...))},
		{"another kind", inBox([]byte{7, 0, 1, 2, 3})},
		{"a short ping", inBox([]byte{1, 0, 1, 2, 3})},
	} {
		p := append([]byte(disco.Magic), from.Public().AppendTo(nil)...)
		p = append(p, from.Shared(to).Seal(m.m.AppendMarshal(nil))...)
		fmt.Printf("%s\t%s\n", m.name, hex.EncodeToString(p))
	}
	fmt.Printf("stun request\t%x\nstun answer 4\t%x\nstun answer 6\t%x\n", stun.Request(tx), stun.Response(tx, v4), stun.Response(tx, v6))
}
