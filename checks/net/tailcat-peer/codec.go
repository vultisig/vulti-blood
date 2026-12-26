package main

import (
	"bufio"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"os"
	"strings"

	"github.com/fxamacker/cbor/v2"
	"github.com/tailscale/tailcat"
	"go4.org/mem"
	"tailscale.com/tailcfg"
	"tailscale.com/types/key"
)

// fixedKey is a published test key: the byte b, 32 times (then clamped by
// the key's own use). Never a device's.
func fixedKey(b byte) key.NodePrivate {
	var raw [32]byte
	for i := range raw {
		raw[i] = b
	}
	raw[0] &= 248
	raw[31] = raw[31]&127 | 64
	return key.NodePrivateFromRaw32(mem.B(raw[:]))
}

func fixedInfo() tailcat.ConnInfo {
	k := fixedKey(0x11)
	ci := tailcat.ConnInfo{ServerPublic: tailcat.NodePublic{NodePublic: k.Public()}, ServerDiscoPublic: tailcat.DiscoPublicForNode(k)}
	for i := range ci.PresharedKey {
		ci.PresharedKey[i] = 0x22
	}
	ci.Region = []*tailcfg.DERPRegion{{RegionID: 7, RegionCode: "tst", RegionName: "Test", Nodes: []*tailcfg.DERPNode{
		{Name: "7a", RegionID: 7, HostName: "derp7a.example", IPv4: "192.0.2.7", IPv6: "2001:db8::7"},
		{Name: "7s", RegionID: 7, HostName: "stun7.example", STUNOnly: true},
	}}}
	return ci
}

func raw(a tailcat.Addr) []byte {
	b, err := base64.RawURLEncoding.DecodeString(strings.TrimPrefix(string(a), "tc"))
	check(err)
	return b
}

func enc(b []byte) string { return "tc" + base64.RawURLEncoding.EncodeToString(b) }

func vectors() {
	show := func(name, a string) {
		fmt.Printf("%-28s %s\n", name, a)
		ci, err := tailcat.ParseAddr(tailcat.Addr(a))
		if err != nil {
			fmt.Printf("%-28s   REJECTED: %v\n", "", err)
			return
		}
		w, _ := tailcat.ParseAddrRaw(tailcat.Addr(a))
		j, _ := json.Marshal(w)
		fmt.Printf("%-28s   wire %s\n", "", j)
		j, _ = json.Marshal(ci.Region)
		fmt.Printf("%-28s   regions %s id=%d\n", "", j, ci.RegionID)
	}
	ci := fixedInfo()
	a := ci.Addr()
	b := raw(a)
	fmt.Println("cbor hex", hex.EncodeToString(b))
	d, err := cbor.Diagnose(b)
	check(err)
	fmt.Println("cbor diag", d)
	show("full", string(a))
	grow := func(n int, tail ...byte) []byte {
		x := append([]byte{b[0] + byte(n)}, b[1:]...)
		return append(x, tail...)
	}
	show("with vn at the end", enc(grow(1, append([]byte("\x62vn\x67vnabcd,"), nil...)...)))
	show("unknown key, map value", enc(grow(1, 0x62, 'z', 'z', 0xa1, 0x01, 0x81, 0xf6)))
	show("unknown integer key", enc(grow(1, 0x05, 0x01)))
	show("uppercase K (32 x 33)", enc(grow(1, append([]byte{0x61, 'K', 0x58, 32}, []byte(strings.Repeat("3", 32))...)...)))
	show("duplicate p (32 x 33)", enc(grow(1, append([]byte{0x61, 'p', 0x58, 32}, []byte(strings.Repeat("3", 32))...)...)))
	show("trailing byte", enc(append(append([]byte{}, b...), 0)))
	show("padding", string(a)+"=")
	show("newline inside", string(a[:9])+"\n"+string(a[9:]))
	show("standard base64 letter", "tc+"+string(a[3:]))
	show("null p only", enc([]byte{0xa1, 0x61, 'p', 0xf6}))
	show("empty map", enc([]byte{0xa0}))
	show("short psk", enc(append([]byte{0xa1, 0x61, 'q', 0x50}, make([]byte, 16)...)))
	id := ci
	id.Region, id.RegionID = nil, 301
	show("region by number", string(id.Addr()))
	h := ci
	h.Hybrid = true
	show("hybrid", string(h.Addr()))
	f := fixedInfo()
	n := f.Region[0].Nodes[0]
	n.HostName, n.IPv4, n.IPv6, n.DERPPort, n.STUNPort, n.InsecureForTests, n.CertName = "127.0.0.1", "127.0.0.1", "none", 3340, 3478, true, "sha256-raw:00"
	show("every node field", string(f.Addr()))
}

// parseStdin parses one address a line and prints its public parts as JSON,
// for comparing another codec with this one.
func parseStdin() {
	in := bufio.NewScanner(os.Stdin)
	for in.Scan() {
		ci, err := tailcat.ParseAddr(tailcat.Addr(in.Text()))
		if err != nil {
			fmt.Printf("{\"error\":%q}\n", err)
			continue
		}
		j, _ := json.Marshal(map[string]any{"p": ci.ServerPublic, "k": ci.ServerDiscoPublic, "has_psk": !ci.PresharedKey.IsZero(),
			"hybrid": ci.Hybrid, "regions": ci.Region, "region_id": ci.RegionID, "reencoded_same": string(ci.Addr()) == in.Text()})
		fmt.Println(string(j))
	}
}
