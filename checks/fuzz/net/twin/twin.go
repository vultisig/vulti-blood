// The originals beside blood/net, for ../net.c: each go_<target> says in one text what the original read out of the bytes, or nothing where it
// refuses them. Pinned by go.mod (tailcat v0.8.0 and its own go.sum). All input is made up; no network.
package main

/*
#include <stdint.h>
#include <stddef.h>
*/
import "C"

import (
	"bufio"
	"bytes"
	"crypto/x509"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/url"
	"regexp"
	"slices"
	"sort"
	"strconv"
	"strings"
	"unicode/utf8"
	"unsafe"

	"github.com/tailscale/tailcat"
	"golang.org/x/net/http/httpproxy"
	"tailscale.com/disco"
	"tailscale.com/net/stun"
	"tailscale.com/tailcfg"
)

func main() {}

// A name a relay may have: small letters, as the map and the addresses have them.
var hostName = regexp.MustCompile(`^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)*$`)

// An HTTPS_PROXY that names a proxy, or nothing at all.
var setting = regexp.MustCompile(`^((https?://)?([A-Za-z0-9._~-]*(:[A-Za-z0-9._~%-]*)?@)?(\[[0-9a-fA-F:.]+\]|[A-Za-z0-9.-]+)(:[0-9]*)?(/[a-z/]*)?)?$`)

// Why the original refused the last bytes.
var why string

// Refusals that Blood does not share, looked at one by one (reports/fuzz/status.md, "Looser than the original"): they stop nothing.
var known = map[string][]string{
	"tcaddr": {"overflows Go's int64"}, // under a key nobody knows: Blood passes over it
	// Names, and extensions that are not marked critical and that the Blood does not use: it passes over them whole.
	"cert": {"invalid RDNSequence", "CRL distribution point", "authority info access", "authority key identifier", "subject key identifier", "certificate policies",
		"policy constraints", "policy mappings", "inhibit any policy", "invalid extended key usages", "malformed extension"},
	"fetch": {"malformed HTTP status code"}, // `200x` is 200
	"proxy": {"after host"},                 // `::1:3128`: Go has no proxy then, Blood one of that name
}

func refused(target string, err error) (string, bool) {
	why = fmt.Sprint(err)
	// A region's name in the list that is no number: Blood goes by what the region says of itself.
	if target == "relaymap" && strings.Contains(why, "of type tailcfg.DERPRegionID") && !strings.Contains(why, ".RegionID of") {
		why = "known"
	}
	for _, k := range known[target] {
		if strings.Contains(why, k) {
			why = "known"
		}
	}
	return "", false
}

//export go_why
func go_why(out *C.uint8_t, room C.size_t) C.int64_t {
	return C.int64_t(copy(unsafe.Slice((*byte)(unsafe.Pointer(out)), int(room)), why))
}

// run gives -1 for a refusal, -3 for a known one, else the length of what it wrote.
func run(d *C.uint8_t, n C.size_t, out *C.uint8_t, room C.size_t, f func([]byte) (string, bool)) C.int64_t {
	b := bytes.Clone(unsafe.Slice((*byte)(unsafe.Pointer(d)), int(n)))
	why = ""
	s, ok := f(b)
	if !ok {
		if why == "known" {
			return -3
		}
		return -1
	}
	return C.int64_t(copy(unsafe.Slice((*byte)(unsafe.Pointer(out)), int(room)), s))
}

func nodes(w *strings.Builder, r *tailcfg.DERPRegion, all bool) {
	fmt.Fprintf(w, "region %d|%s|%s\n", r.RegionID.Int64(), r.RegionCode, r.RegionName)
	for _, n := range r.Nodes {
		if !all && (n == nil || n.STUNOnly || n.HostName == "") {
			continue
		}
		x := 0
		if n.InsecureForTests {
			x = 1
		}
		fmt.Fprintf(w, "node %s|%d|%s|%s|%s|%s|%d|%d|%d\n", n.Name, n.RegionID.Int64(), n.HostName, n.CertName, n.IPv4, n.IPv6, n.STUNPort, n.DERPPort, x)
	}
}

//export go_tcaddr
func go_tcaddr(d *C.uint8_t, n C.size_t, out *C.uint8_t, room C.size_t) C.int64_t {
	return run(d, n, out, room, func(b []byte) (string, bool) {
		ci, err := tailcat.ParseAddr(tailcat.Addr(b))
		if err != nil {
			return refused("tcaddr", err)
		}
		var w strings.Builder
		sp, dp := ci.ServerPublic.Raw32(), ci.ServerDiscoPublic.Raw32()
		w.Write(sp[:])
		w.Write(dp[:])
		w.Write(ci.PresharedKey[:])
		fmt.Fprintf(&w, "%d\n", ci.RegionID.Int64())
		for _, r := range ci.Region {
			nodes(&w, r, true)
		}
		return w.String(), true
	})
}

//export go_stun
func go_stun(d *C.uint8_t, n C.size_t, out *C.uint8_t, room C.size_t) C.int64_t {
	return run(d, n, out, room, func(b []byte) (string, bool) {
		tx, a, err := stun.ParseResponse(b)
		if err != nil {
			return refused("stun", err)
		}
		ip := a.Addr().As16()
		return fmt.Sprintf("%x %x %d", tx[:], ip[:], a.Port()), true
	})
}

//export go_disco
func go_disco(d *C.uint8_t, n C.size_t, out *C.uint8_t, room C.size_t) C.int64_t {
	return run(d, n, out, room, func(b []byte) (string, bool) {
		m, err := disco.Parse(b)
		if err != nil {
			return refused("disco", err)
		}
		switch m := m.(type) {
		case *disco.Ping:
			k := m.NodeKey.Raw32()
			return fmt.Sprintf("ping %x %x", m.TxID[:], k[:]), true
		case *disco.Pong:
			ip := m.Src.Addr().As16()
			return fmt.Sprintf("pong %x %x %d", m.TxID[:], ip[:], m.Src.Port()), true
		case *disco.CallMeMaybe:
			s := "call"
			for i, e := range m.MyNumber {
				if i == 64 { // disco.blood's MAX_ENDS, on purpose
					break
				}
				ip := e.Addr().As16()
				s += fmt.Sprintf(" %x %d", ip[:], e.Port())
			}
			return s, true
		}
		return "", false
	})
}

//export go_relaymap
func go_relaymap(d *C.uint8_t, n C.size_t, out *C.uint8_t, room C.size_t) C.int64_t {
	return run(d, n, out, room, func(b []byte) (string, bool) {
		var m tailcfg.DERPMap
		if err := json.Unmarshal(b, &m); err != nil {
			return refused("relaymap", err)
		}
		var all []*tailcfg.DERPRegion
		for _, r := range m.Regions {
			if r != nil && !r.Avoid && r.RegionID != 0 && slices.ContainsFunc(r.Nodes, func(n *tailcfg.DERPNode) bool { return n != nil && !n.STUNOnly && n.HostName != "" }) {
				all = append(all, r)
			}
		}
		// Of two with one number either may be first: the one that sorts first by its text, here and in Blood's dump.
		var texts []string
		for _, r := range all {
			var w strings.Builder
			nodes(&w, r, false)
			texts = append(texts, w.String())
		}
		sort.Strings(texts)
		return strings.Join(texts, ""), true
	})
}

//export go_fetch
func go_fetch(d *C.uint8_t, n C.size_t, out *C.uint8_t, room C.size_t) C.int64_t {
	return run(d, n, out, room, func(b []byte) (string, bool) {
		q := &http.Request{Method: "GET"}
		if len(b) > 8 && b[8] != ' ' || strings.Contains(strings.ReplaceAll(string(b), "\r\n", ""), "\n") { // Blood does not look at the one, and Go ends lines at the other
			why = "known"
			return "", false
		}
		br := bufio.NewReader(bytes.NewReader(b))
		for {
			r, err := http.ReadResponse(br, q)
			if err != nil {
				return refused("fetch", err)
			}
			if r.StatusCode >= 100 && r.StatusCode < 200 && r.StatusCode != 101 {
				continue
			}
			all, err := io.ReadAll(r.Body)
			if err != nil {
				return refused("fetch", err)
			}
			return string(all), true
		}
	})
}

//export go_proxy
func go_proxy(d *C.uint8_t, n C.size_t, out *C.uint8_t, room C.size_t) C.int64_t {
	return run(d, n, out, room, func(b []byte) (string, bool) {
		if !utf8.Valid(b) { // a setting is text; how broken text is mended is nobody's rule
			why = "known"
			return "", false
		}
		host, rest, _ := strings.Cut(string(b), "\n")
		proxy, no, _ := strings.Cut(rest, "\n")
		if !setting.MatchString(proxy) { // nonsense is read otherwise here and there: reports/fuzz/status.md
			why = "known"
			return "", false
		}
		ip := net.ParseIP(host)
		if ip == nil && !hostName.MatchString(host) {
			why = "known" // no relay has such a name
			return "", false
		}
		if strings.Contains(host, ":") {
			host = "[" + host + "]"
		}
		u, err := (&httpproxy.Config{HTTPSProxy: proxy, NoProxy: no}).ProxyFunc()(&url.URL{Scheme: "https", Host: host + ":443"})
		if err != nil || u == nil {
			if _, bad := url.Parse("http://" + proxy); bad != nil {
				err = bad
			}
			return refused("proxy", err)
		}
		// A port that is none: Blood says so by a host that is none.
		if p := u.Port(); p != "" {
			if n, err := strconv.Atoi(p); err != nil || n < 1 || n > 65535 {
				return "", true
			}
		}
		return u.Hostname(), true
	})
}

//export go_cert
func go_cert(d *C.uint8_t, n C.size_t, out *C.uint8_t, room C.size_t) C.int64_t {
	return run(d, n, out, room, func(b []byte) (string, bool) {
		c, err := x509.ParseCertificate(b)
		if err != nil {
			return refused("cert", err)
		}
		return fmt.Sprintf("%d %d %t", c.NotBefore.Unix(), c.NotAfter.Unix(), c.BasicConstraintsValid && c.IsCA), true
	})
}
