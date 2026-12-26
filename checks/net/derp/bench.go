package main

import (
	"fmt"
	"os"
	"strings"
	"time"

	"go4.org/mem"
	"golang.org/x/crypto/nacl/box"
	"golang.org/x/crypto/nacl/secretbox"
	"golang.org/x/crypto/salsa20/salsa"
	"tailscale.com/derp"
	"tailscale.com/types/key"
)

// best of 15 runs of about 3 ms, the two sides in turn.
func beside(what string, goes, bloods func()) {
	n := 1
	for {
		t := time.Now()
		for range n {
			goes()
		}
		if time.Since(t) > 3*time.Millisecond {
			break
		}
		n *= 2
	}
	best := [2]time.Duration{1 << 62, 1 << 62}
	for range 15 {
		for i, f := range []func(){goes, bloods} {
			t := time.Now()
			for range n {
				f()
			}
			best[i] = min(best[i], time.Since(t))
		}
	}
	g, b := float64(best[0].Nanoseconds())/float64(n), float64(best[1].Nanoseconds())/float64(n)
	fmt.Printf("  %-34s Go %10.0f ns  Blood %10.0f ns  %.2f\n", what, g, b, b/g)
}

func bench() {
	load, _ := os.ReadFile("/proc/loadavg")
	fmt.Printf("bench, load %s\n", strings.TrimSpace(string(load)))
	r := newRng(1)
	beside("the crossing from Go to C alone", func() {}, crossing)
	private, public, nonce := r.bytes(32), r.bytes(32), r.bytes(24)
	out := make([]byte, 32)
	var o [32]byte
	beside("hsalsa20", func() { salsa.HSalsa20(&o, (*[16]byte)(nonce), a32(private), &salsa.Sigma) }, func() { bHSalsa20(private, nonce[:16], out) })
	beside("shared key (X25519, HSalsa20)", func() { box.Precompute(&o, a32(public), a32(private)) }, func() { bShared(private, public, out) })
	for _, l := range []int{0, 46, 100, 200, 1280, 8192, 65536} {
		plain := r.bytes(l)
		sealed := secretbox.Seal(nil, plain, a24(nonce), a32(private))
		room, back := make([]byte, 0, l+16), make([]byte, l)
		beside(fmt.Sprintf("seal %d", l), func() { secretbox.Seal(room, plain, a24(nonce), a32(private)) }, func() { bSeal(private, nonce, plain, room[:l+16]) })
		beside(fmt.Sprintf("open %d", l), func() { secretbox.Open(back[:0], sealed, a24(nonce), a32(private)) }, func() { bOpen(private, nonce, sealed, back) })
	}
	// A whole connection: the keys, client info, server info, and packets.
	node := r.bytes(32)
	relay := key.NewNode()
	hello := []byte(heads[0])
	hello = frame(hello, 1, []byte(derp.Magic), relay.Public().AppendTo(nil))
	hello = frame(hello, 3, relay.SealTo(key.NodePrivateFromRaw32(mem.B(node)).Public(), []byte(infos[0])))
	big := make([]byte, 0, 1<<20)
	events := make([]byte, 1<<20)
	for _, x := range []struct{ n, size int }{{0, 0}, {200, 1312}, {10, 65536}} {
		big = append(big[:0], hello...)
		for range x.n {
			big = frame(big, 5, r.bytes(32), make([]byte, x.size))
		}
		script := op(nil, 'r', big)
		beside(fmt.Sprintf("connect, then %d packets of %d", x.n, x.size),
			func() { goRun(key.NodePrivateFromRaw32(mem.B(node)), "tailcat-client", big) },
			func() { bRun("relay.example", node, "tailcat-client", nonce, script, events) })
	}
}
