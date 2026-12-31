// What Tailscale's netmon.LocalAddresses makes of made-up interfaces: ends text|table FILE. text: a line is "NAME FLAGS ADDRESS/BITS", an empty one ends a case. table: a
// line is a kernel's table of Apple's in hex, read by Go's own internal/routebsd (ends.sh copies it into ./rib).
package main

import (
	"encoding/hex"
	"fmt"
	"net"
	"net/netip"
	"os"
	"slices"
	"strconv"
	"strings"

	"example.invalid/rib"
	"tailscale.com/net/netmon"
)

func main() {
	b, err := os.ReadFile(os.Args[2])
	if err != nil {
		panic(err)
	}
	if text := strings.TrimSpace(string(b)); os.Args[1] == "table" {
		for _, l := range strings.Split(text, "\n") {
			raw, err := hex.DecodeString(l)
			if err != nil {
				panic(err)
			}
			var all []netmon.Interface
			ifs, addrs, err := rib.Read(raw)
			if err != nil {
				panic(err)
			}
			for i := range ifs {
				all = append(all, netmon.Interface{Interface: &ifs[i], AltAddrs: append([]net.Addr{}, addrs[ifs[i].Index]...)})
			}
			tell(all)
		}
	} else {
		for _, c := range strings.Split(text, "\n\n") {
			tell(made(c))
		}
	}
}

func made(c string) []netmon.Interface {
	var all []netmon.Interface
	for _, l := range strings.Split(c, "\n") {
		f := strings.Fields(l)
		flags, _ := strconv.Atoi(f[1])
		p := netip.MustParsePrefix(f[2])
		a := &net.IPNet{IP: p.Addr().AsSlice(), Mask: net.CIDRMask(p.Bits(), p.Addr().BitLen())}
		i := slices.IndexFunc(all, func(x netmon.Interface) bool { return x.Name == f[0] })
		if i < 0 {
			i = len(all)
			n := &net.Interface{Index: i + 1, Name: f[0]}
			if flags&1 != 0 {
				n.Flags |= net.FlagUp
			}
			if flags&8 != 0 {
				n.Flags |= net.FlagLoopback
			}
			all = append(all, netmon.Interface{Interface: n, AltAddrs: []net.Addr{}})
		}
		all[i].AltAddrs = append(all[i].AltAddrs, a)
	}
	return all
}

func tell(all []netmon.Interface) {
	netmon.RegisterInterfaceGetter(func() ([]netmon.Interface, error) { return all, nil })
	regular, loops, err := netmon.LocalAddresses()
	if err != nil {
		panic(err)
	}
	// As magicsock's determineEndpoints without a word from STUN.
	if len(regular) == 0 {
		regular = loops
	}
	var out []string
	for _, a := range regular {
		b := a.As16()
		out = append(out, fmt.Sprintf("%x", b))
	}
	slices.Sort(out)
	fmt.Println(strings.Join(out, " "))
}
