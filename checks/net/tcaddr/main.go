// Command vn-tcaddr compares blood/net/tcaddr with tailcat v0.8.0's own
// address code, and with Vulti's Kotlin for the address inside the address.
//
//	vn-tcaddr SEED ROUNDS          tailcat, in this program
//	vn-tcaddr SEED ROUNDS kotlin   writes questions to stdout, for kotlin.sh
//	vn-tcaddr check FILE           Kotlin's answers against the Blood's
//	vn-tcaddr bench                the time of each beside tailcat's
//
// All keys are random test keys. No network.
package main

/*
#cgo LDFLAGS: -lvn_tcaddr -lm -lpthread -ldl
#include <stdint.h>
#include <stddef.h>
int64_t vn_tc_dump(const uint8_t*, size_t, uint8_t*, size_t);
int64_t vn_tc_read(const uint8_t*, size_t);
int64_t vn_tc_again(const uint8_t*, size_t, uint8_t*, size_t);
int64_t vn_tc_join(const uint8_t*, size_t, const uint8_t*, size_t, uint8_t*, size_t);
int64_t vn_tc_split(const uint8_t*, size_t, uint8_t*, size_t);
int32_t blood_last_trap_code(void);
*/
import "C"

import (
	"bufio"
	"encoding/base64"
	"fmt"
	"math/rand/v2"
	"os"
	"runtime"
	"strconv"
	"strings"
	"time"
	"unsafe"

	"github.com/tailscale/tailcat"
	"go4.org/mem"
	"tailscale.com/tailcfg"
	"tailscale.com/types/key"
)

func p(b []byte) (*C.uint8_t, C.size_t) {
	if len(b) == 0 {
		return nil, 0
	}
	return (*C.uint8_t)(unsafe.Pointer(&b[0])), C.size_t(len(b))
}

func done(n C.int64_t, out []byte) (string, int) {
	if t := C.blood_last_trap_code(); t != 0 {
		panic(fmt.Sprint("Blood trapped: ", t))
	}
	if n < 0 {
		return "", int(n)
	}
	return string(out[:n]), 0
}

func dump(s string) (string, int) {
	runtime.LockOSThread()
	defer runtime.UnlockOSThread()
	out := make([]byte, 8192)
	a, n := p([]byte(s))
	o, c := p(out)
	return done(C.vn_tc_dump(a, n, o, c), out)
}
func again(s string) (string, int) {
	runtime.LockOSThread()
	defer runtime.UnlockOSThread()
	out := make([]byte, 8192)
	a, n := p([]byte(s))
	o, c := p(out)
	return done(C.vn_tc_again(a, n, o, c), out)
}
func split(s string) string {
	runtime.LockOSThread()
	defer runtime.UnlockOSThread()
	out := make([]byte, 8192)
	a, n := p([]byte(s))
	o, c := p(out)
	r, _ := done(C.vn_tc_split(a, n, o, c), out)
	return r
}
func join(s, vn string) string {
	runtime.LockOSThread()
	defer runtime.UnlockOSThread()
	out := make([]byte, 8192)
	a, n := p([]byte(s))
	b, m := p([]byte(vn))
	o, c := p(out)
	r, _ := done(C.vn_tc_join(a, n, b, m, o, c), out)
	return r
}

// want is the dump of what tailcat reads, or false.
func want(s string) (string, bool, error) {
	ci, err := tailcat.ParseAddr(tailcat.Addr(s))
	if err != nil {
		return "", false, err
	}
	var b strings.Builder
	sp, dp := ci.ServerPublic.Raw32(), ci.ServerDiscoPublic.Raw32()
	b.Write(sp[:])
	b.Write(dp[:])
	b.Write(ci.PresharedKey[:])
	fmt.Fprintf(&b, "%d\n", ci.RegionID.Int64())
	for _, r := range ci.Region {
		fmt.Fprintf(&b, "region %d|%s|%s\n", r.RegionID.Int64(), r.RegionCode, r.RegionName)
		for _, n := range r.Nodes {
			x := 0
			if n.InsecureForTests {
				x = 1
			}
			fmt.Fprintf(&b, "node %s|%d|%s|%s|%s|%s|%d|%d|%d\n", n.Name, n.RegionID.Int64(), n.HostName, n.CertName, n.IPv4, n.IPv6, n.STUNPort, n.DERPPort, x)
		}
	}
	return b.String(), true, nil
}

type gen struct{ *rand.Rand }

func (g gen) key() (k [32]byte) {
	for i := range k {
		k[i] = byte(g.Uint32())
	}
	return
}
func (g gen) one(xs ...string) string { return xs[g.IntN(len(xs))] }

// info is a random address of the kind servers give out, and stranger ones.
func (g gen) info() tailcat.ConnInfo {
	var ci tailcat.ConnInfo
	k := g.key()
	k[0] &= 248
	k[31] = k[31]&127 | 64
	priv := key.NodePrivateFromRaw32(mem.B(k[:]))
	ci.ServerPublic = tailcat.NodePublic{NodePublic: priv.Public()}
	if g.IntN(20) > 0 {
		ci.ServerDiscoPublic = tailcat.DiscoPublicForNode(priv)
	}
	if g.IntN(10) > 0 {
		ci.PresharedKey = tailcat.PresharedKey(g.key())
	}
	ci.Hybrid = g.IntN(30) == 0
	if g.IntN(10) == 0 {
		ci.RegionID = tailcfg.DERPRegionID(g.IntN(100000))
	}
	for range []int{0, 1, 1, 1, 1, 2, 3}[g.IntN(7)] {
		r := &tailcfg.DERPRegion{RegionID: tailcfg.DERPRegionID(g.IntN(900)), RegionCode: "x"}
		for range g.IntN(4) {
			r.Nodes = append(r.Nodes, &tailcfg.DERPNode{
				Name: g.one("", "1a", "7b"), HostName: g.one("", "derp1.example", "relay.example.org", "127.0.0.1", "é.example"), CertName: g.one("", "", "", "sha256-raw:00", "other"),
				IPv4: g.one("", "192.0.2.7", "none"), IPv6: g.one("", "2001:db8::7", "none"), STUNPort: []int{0, 0, -1, 3478, 24}[g.IntN(5)], DERPPort: []int{0, 0, 443, 8443, 70000}[g.IntN(5)],
				InsecureForTests: g.IntN(10) == 0, STUNOnly: g.IntN(10) == 0})
		}
		ci.Region = append(ci.Region, r)
	}
	return ci
}

func (g gen) vn() string {
	s := g.one("", "/", "/x/", "ü/")
	for g.IntN(6) == 0 {
		s += strings.Repeat("p", g.IntN(150))
	}
	return "vn" + strings.Repeat("0123456789abcdef", 4) + "," + g.one("https://r.example", "http://127.0.0.1:3340") + s
}

// damage changes an address, in its bytes or its text.
func (g gen) damage(s string) string {
	b, err := base64.RawURLEncoding.DecodeString(s[2:])
	if err != nil || g.IntN(8) == 0 || len(b) == 0 {
		t := []byte(s)
		at := g.IntN(len(t))
		switch g.IntN(4) {
		case 0:
			t[at] = byte(g.Uint32())
		case 1:
			t = t[:at]
		case 2:
			t = append(t, g.one("=", "\n", "A", " ")...)
		default:
			t = append(t[:at:at], append([]byte(g.one("\n", "\r", "+", "/", "-")), t[at:]...)...)
		}
		return string(t)
	}
	for range 1 + g.IntN(3) {
		at := g.IntN(len(b))
		switch g.IntN(8) {
		case 0:
			b[at] = byte(g.Uint32())
		case 1:
			b[at] ^= 1 << g.IntN(8)
		case 2:
			b = b[:at+1]
		case 3: // one more pair in the map
			b[0]++
			b = append(b, g.one("\x61p\xf6", "\x61K\x58\x20"+strings.Repeat("3", 32), "\x61y\xf5", "\x61y\xf4", "\x62vn\x63vnx", "\x01\x02", "\x61z\xa1\x01\x81\xf6", "\x61i\x07", "\x61i\x26", "\x61i\xf9\x3c\x00", "\x61i\xc2\x41\x01", "\x61r\x80",
				"\x61q\x58\x20"+strings.Repeat("\x00", 32), "\x61v\x7f\x61a\xff", "\xf6\x01", "\x61w\x61\xff", "\x61z\xc1\x61p", "\xc1\x61p\x01")...)
		case 4:
			b[at] = []byte{0x60, 0x61, 0x80, 0xa0, 0xf6, 0xf7, 0xf5, 0x9f, 0xbf, 0xff}[g.IntN(10)]
		case 5:
			b = append(b[:at:at], append([]byte{byte(g.Uint32())}, b[at:]...)...)
		default: // a letter that is a key
			for i := range b {
				j := (i + at) % len(b)
				if b[j] == 0x61 && j+1 < len(b) {
					b[j+1] = "pkqyricmNnht46sdxPKQYRICMHTSDXvz"[g.IntN(32)]
					break
				}
			}
		}
	}
	return "tc" + base64.RawURLEncoding.EncodeToString(b)
}

func main() {
	if os.Args[1] == "check" {
		check(os.Args[2])
		return
	}
	if os.Args[1] == "bench" {
		bench()
		return
	}
	seed, _ := strconv.ParseUint(os.Args[1], 10, 64)
	rounds, _ := strconv.Atoi(os.Args[2])
	g := gen{rand.New(rand.NewPCG(seed, 7))}
	if len(os.Args) > 3 {
		questions(g, rounds)
		return
	}
	wrong := 0
	say := func(what string, why ...any) {
		if wrong++; wrong <= 8 {
			fmt.Println("MISMATCH", what, fmt.Sprintln(why...)) // random keys: nothing here is anyone's
		}
	}
	same, written, refusedRight, dmgSame, dmgBoth, stricter := 0, 0, 0, 0, 0, map[int]int{}
	for range rounds {
		ci := g.info()
		s := string(ci.Addr())
		w, ok, err := want(s)
		if !ok {
			panic(err)
		}
		d, code := dump(s)
		mustRefuse := 0
		switch {
		case len(s) > 600:
			mustRefuse = -1
		case ci.Hybrid:
			mustRefuse = -4
		case ci.ServerDiscoPublic.IsZero():
			mustRefuse = -3
		}
		switch {
		case code != mustRefuse:
			say("read", code, mustRefuse, s)
		case code != 0:
			refusedRight++
		case d != w:
			say("read", s)
		default:
			same++
			if a, _ := again(s); a == s {
				written++
			} else {
				say("written", s, a)
			}
		}
		for range 6 {
			x := g.damage(s)
			d, code := dump(x)
			w, ok, _ := want(x)
			switch {
			case code == 0 && !ok:
				say("damaged: only the Blood takes it", x)
			case code == 0 && d != w:
				say("damaged: read differently", x)
			case code == 0:
				dmgSame++
			case !ok:
				dmgBoth++
			default:
				stricter[code]++
			}
		}
	}
	fmt.Printf("seed %d: read %d same, written %d same, %d refused as they should be; damaged: %d same, %d refused by both, stricter than tailcat: text %d, form %d, no key %d, hybrid %d; MISMATCHES %d\n",
		seed, same, written, refusedRight, dmgSame, dmgBoth, stricter[-1], stricter[-2], stricter[-3], stricter[-4], wrong)
	if wrong > 0 {
		os.Exit(1)
	}
}

// questions: a line each, "S address" or "J address<tab>iroh address".
func questions(g gen, rounds int) {
	w := bufio.NewWriter(os.Stdout)
	defer w.Flush()
	clean := func(s string) string {
		return strings.Map(func(r rune) rune {
			if r < ' ' || r == 0xFFFD {
				return -1
			}
			return r
		}, s)
	}
	for range rounds {
		ci := g.info()
		s := string(ci.Addr())
		vn := g.vn()
		if g.IntN(20) == 0 {
			vn = g.one("", "v", "vn", "vnx", "xx", strings.Repeat("vn", 201), "vn"+strings.Repeat("a", 398))
		}
		if len(s) <= 600 {
			fmt.Fprintf(w, "J\t%s\t%s\n", s, vn)
			fmt.Fprintf(w, "S\t%s\n", s)
		}
		both := join(s, vn)
		if len(both) > 600 {
			continue
		}
		fmt.Fprintf(w, "S\t%s\n", both)
		fmt.Fprintf(w, "J\t%s\t%s\n", both, g.vn())
		for range 3 {
			if x := clean(g.damage(both)); len(x) <= 600 {
				fmt.Fprintf(w, "S\t%s\n", x)
				fmt.Fprintf(w, "J\t%s\t%s\n", x, vn)
			}
		}
	}
	// The edges: how many pairs the map may have, and where a text's header grows.
	for n := 0x9e; n <= 0xba; n++ {
		s := "tc" + base64.RawURLEncoding.EncodeToString([]byte{byte(n), 0x61, 'p', 0x01})
		fmt.Fprintf(w, "J\t%s\tvnabc\nS\t%s\nS\t%s\n", s, s, "tc"+base64.RawURLEncoding.EncodeToString([]byte{byte(n), 0x61, 'p', 0x01, 0x62, 'v', 'n', 0x63, 'v', 'n', 'x'}))
	}
	for _, n := range []int{2, 3, 22, 23, 24, 25, 254, 255, 256, 257, 399, 400, 401} {
		vn := "vn" + strings.Repeat("a", n-2)
		fmt.Fprintf(w, "J\ttcoWFwAQ\t%s\nS\t%s\n", vn, join("tcoWFwAQ", vn))
	}
	for _, s := range []string{"", "t", "tc", "tcoQ", "tcoA", "tct3", "tc-", "vn", "vnx", "x", "tcoWJ2bg"} {
		fmt.Fprintf(w, "S\t%s\nJ\t%s\tvnabc\n", s, s)
	}
}

// check reads the questions with Kotlin's answers after them.
func check(file string) {
	f, err := os.Open(file)
	if err != nil {
		panic(err)
	}
	in := bufio.NewScanner(f)
	in.Buffer(nil, 1<<20)
	same, wrong, bits := 0, 0, 0
	for in.Scan() {
		c := strings.Split(in.Text(), "\t")
		var mine, theirs string
		one := strings.NewReplacer("\n", "\x01", "\r", "\x02", "\t", "\x03") // Main.kt's
		if c[0] == "S" {
			mine, theirs = one.Replace(split(c[1])), c[2]+"\x01"+c[3]
		} else {
			mine, theirs = one.Replace(join(c[1], c[2])), c[3]
		}
		if mine == theirs {
			same++
			continue
		}
		// Java's reader passes over "=" at the end and bits left over in the last letter; the Blood takes neither.
		if _, err := base64.RawURLEncoding.Strict().DecodeString(strings.TrimPrefix(c[1], "tc")); err != nil && strings.HasPrefix(c[1], "tc") {
			bits++
			continue
		}
		if wrong++; wrong <= 8 {
			fmt.Printf("MISMATCH %q\n  Blood  %q\n  Kotlin %q\n", c, mine, theirs)
		}
	}
	fmt.Printf("Kotlin: %d same, %d where only Kotlin reads text that is not strict base64; MISMATCHES %d\n", same, bits, wrong)
	if wrong > 0 {
		os.Exit(1)
	}
}

// bench: the best of 15, the same addresses for both, inputs changing each call.
func bench() {
	runtime.LockOSThread()
	g := gen{rand.New(rand.NewPCG(1, 7))}
	var all []string
	for len(all) < 2000 {
		ci := g.info()
		if s := string(ci.Addr()); len(s) <= 600 && !ci.Hybrid && !ci.ServerDiscoPublic.IsZero() {
			all = append(all, s)
		}
	}
	best := func(f func(string)) float64 {
		b := 1e18
		for range 15 {
			t := time.Now()
			for _, s := range all {
				f(s)
			}
			b = min(b, float64(time.Since(t).Nanoseconds())/float64(len(all)))
		}
		return b
	}
	out := make([]byte, 8192)
	o, c := p(out)
	read := func(s string) {
		a, n := p(unsafe.Slice(unsafe.StringData(s), len(s)))
		C.vn_tc_read(a, n)
	}
	b, t := best(read), best(func(s string) { tailcat.ParseAddr(tailcat.Addr(s)) })
	fmt.Printf("read: Blood %.0f ns, tailcat %.0f ns, ratio %.2f\n", b, t, b/t)
	b = best(func(s string) {
		a, n := p(unsafe.Slice(unsafe.StringData(s), len(s)))
		C.vn_tc_again(a, n, o, c)
	})
	t = best(func(s string) { ci, _ := tailcat.ParseAddr(tailcat.Addr(s)); ci.Addr() })
	fmt.Printf("read and write: Blood %.0f ns, tailcat %.0f ns, ratio %.2f\n", b, t, b/t)
}
