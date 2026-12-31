// Command tailcat-peer runs the real tailcat (v0.8.0, the clone beside it)
// against a DERP and STUN server of its own on 127.0.0.1, as a peer to test
// another implementation with. It refuses to run in a network namespace that
// has any interface but loopback (see loopbackOnly), so nothing can leave.
// Test keys only; it prints no secret (a tailcat address is one: it holds
// the pre-shared key, so addresses go to files, not to the terminal).
package main

import (
	"bytes"
	"context"
	crand "crypto/rand"
	"crypto/sha256"
	"crypto/tls"
	"crypto/x509"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"log"
	"net"
	"net/http"
	"os"
	"strings"
	"time"

	"github.com/tailscale/tailcat"
	"tailscale.com/envknob"
	"tailscale.com/tailcfg"
	"tailscale.com/types/logger"
)

const qrPort, syncPort = 47823, 47824

var noH2 = map[string]func(*http.Server, *tls.Conn, http.Handler){}

func check(err error) {
	if err != nil {
		fmt.Fprintln(os.Stderr, "error:", err)
		os.Exit(1)
	}
}

// loopbackOnly stops the program unless loopback is the only interface, or the others are those of ../libtailcat/netlab.py, whose
// addresses are nobody's (RFC 5737). VN_RIG=1 is for the machines rented for tests (checks/net/rig), whose relay is this one: `serve` alone.
func loopbackOnly() {
	if os.Getenv("VN_RIG") == "1" && len(os.Args) > 1 && os.Args[1] == "serve" {
		return
	}
	ifs, err := net.Interfaces()
	check(err)
	for _, i := range ifs {
		if i.Flags&net.FlagLoopback == 0 {
			if as, err := i.Addrs(); err == nil && len(as) > 0 && strings.HasPrefix(as[0].String(), "198.51.100.") {
				continue
			}
			check(fmt.Errorf("interface %s exists: run under ./loopback.sh", i.Name))
		}
	}
	for _, e := range os.Environ() {
		if k, _, _ := strings.Cut(e, "="); strings.HasSuffix(strings.ToLower(k), "_proxy") && !strings.EqualFold(k, "no_proxy") {
			os.Unsetenv(k)
		}
	}
}

func main() {
	cmd := ""
	if len(os.Args) > 1 {
		cmd = os.Args[1]
	}
	fs := flag.NewFlagSet(cmd, flag.ExitOnError)
	size := fs.Int("size", 1<<20, "bytes to send each way")
	verbose := fs.Bool("v", false, "tailcat's own log, on stderr")
	relayed := fs.Bool("relayed", false, "never use a direct path")
	plain := fs.Bool("plain", false, "DERP over plain HTTP through the counting tap, in place of TLS")
	refuse := fs.Bool("refuse-derp", false, "the relay refuses Upgrade: DERP, so clients use WebSocket")
	file := fs.String("file", "", "serve: write the address and region here (0600); dial: read them")
	region := fs.String("region", "", "serve: a tailcfg.DERPRegion in JSON to use in place of the own relay")
	legacyMSS := fs.Int("mss", 1220, "mini: MSS option to send (0: no options)")
	if len(os.Args) > 2 {
		fs.Parse(os.Args[2:])
	}
	if *verbose {
		logf = log.Printf
	}
	switch cmd {
	case "disco":
		discoVectors()
		return
	case "vectors":
		vectors()
		return
	case "parse":
		parseStdin()
		return
	}
	loopbackOnly()
	if *relayed {
		envknob.Setenv("TS_DEBUG_NEVER_DIRECT_UDP", "true")
	}
	if *plain {
		envknob.Setenv("TS_DEBUG_USE_DERP_HTTP", "true")
	}
	switch cmd {
	case "selftest":
		selftest(*size, *plain, *refuse)
	case "serve":
		serve(*file, *plain, *refuse, *region)
	case "dial":
		b, err := os.ReadFile(*file)
		check(err)
		var s served
		check(json.Unmarshal(b, &s))
		c := &tailcat.Client{Server: tailcat.Addr(s.Address), Logf: logf}
		defer c.Close()
		check(echoOnce(c, qrPort, *size))
		path(c)
	case "shake":
		shake(*file, *size)
	case "hold":
		b, err := os.ReadFile(*file)
		check(err)
		var s served
		check(json.Unmarshal(b, &s))
		hold(&tailcat.Client{Server: tailcat.Addr(s.Address), Logf: logf}, *size)
	case "miniclient":
		envknob.Setenv("TS_DEBUG_USE_DERP_HTTP", "true")
		miniClient(*size, *legacyMSS)
	case "stranger":
		envknob.Setenv("TS_DEBUG_USE_DERP_HTTP", "true")
		stranger(50)
	case "hostile":
		hostile(fs.Arg(0))
	case "miniserver":
		envknob.Setenv("TS_DEBUG_USE_DERP_HTTP", "true")
		miniServer()
	default:
		fmt.Fprintln(os.Stderr, "usage: tailcat-peer vectors|parse|selftest|serve|dial|hold|miniclient|miniserver|hostile|stranger [flags]")
		os.Exit(2)
	}
}

// shake makes n connections to serve's relay with a TLS handshake each and nothing after, and times them.
func shake(file string, n int) {
	b, err := os.ReadFile(file)
	check(err)
	var s served
	check(json.Unmarshal(b, &s))
	roots := x509.NewCertPool()
	roots.AppendCertsFromPEM([]byte(s.Cert))
	// As Go does it of itself, with X25519MLKEM768, and with X25519 alone as Blood.
	for _, groups := range [][]tls.CurveID{nil, {tls.X25519}} {
		t0 := time.Now()
		var used tls.CurveID
		for range n {
			c, err := tls.Dial("tcp4", fmt.Sprintf("127.0.0.1:%d", s.TLS), &tls.Config{RootCAs: roots, ServerName: "127.0.0.1", CurvePreferences: groups})
			check(err)
			used = c.ConnectionState().CurveID
			c.Close()
		}
		fmt.Printf("%d handshakes with %v, %d us each\n", n, used, time.Since(t0).Microseconds()/int64(n))
	}
}

// hold keeps one connection for so many seconds, a line a second, each to
// come back: past 120 s the tunnel's keys are renewed under it.
func hold(c *tailcat.Client, seconds int) {
	defer c.Close()
	ctx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
	conn, err := c.DialTCPPort(ctx, syncPort)
	cancel()
	check(err)
	defer conn.Close()
	var slowest time.Duration
	for i := range seconds {
		line := fmt.Sprintf("line %d of a long connection", i)
		t0 := time.Now()
		check(conn.SetDeadline(t0.Add(5 * time.Second)))
		_, err := io.WriteString(conn, line)
		check(err)
		b := make([]byte, len(line))
		_, err = io.ReadFull(conn, b)
		check(err)
		if string(b) != line {
			check(errors.New("a line came back as another"))
		}
		slowest = max(slowest, time.Since(t0))
		time.Sleep(time.Until(t0.Add(time.Second)))
	}
	fmt.Printf("held for %d s: %d lines back, the slowest after %v\n", seconds, seconds, slowest.Round(time.Millisecond))
}

var logf logger.Logf = logger.Discard

type served struct {
	Address string              `json:"address"`
	Region  *tailcfg.DERPRegion `json:"region"`
	TLS     int                 `json:"derp_tls_port"`
	Plain   int                 `json:"derp_plain_port"`
	STUN    int                 `json:"stun_port"`
	Cert    string              `json:"derp_tls_cert"` // PEM, the root to check the relay by
}

func newServer(region *tailcfg.DERPRegion) *tailcat.Server {
	s := &tailcat.Server{Region: region, Logf: logf} // an explicit Region: no map is fetched, no region picked
	for _, port := range []int{qrPort, syncPort} {
		ln, err := s.Listen(context.Background(), "tcp", fmt.Sprintf(":%d", port))
		check(err)
		go func() {
			for {
				c, err := ln.Accept()
				if err != nil {
					return
				}
				go func() {
					n, _ := io.Copy(c, c)
					c.Close()
					fmt.Printf("server: port %d echoed %d bytes\n", port, n)
				}()
			}
		}()
	}
	return s
}

func (r *relay) regionFor(plain bool) *tailcfg.DERPRegion {
	if plain {
		return r.region(portOf(r.tap.Addr()))
	}
	return r.region(portOf(r.tls.Listener.Addr()))
}

func selftest(size int, plain, refuse bool) {
	r := startRelay(refuse)
	s := newServer(r.regionFor(plain))
	c := tailcat.NewClient(s.TailcatAddr())
	c.Logf = logf
	t0 := time.Now()
	check(echoOnce(c, qrPort, size))
	check(echoOnce(c, syncPort, 1000))
	fmt.Printf("client: both echoes done in %v\n", time.Since(t0).Round(time.Millisecond))
	path(c)
	check(echoOnce(c, qrPort, size)) // again, on whatever path it now has
	time.Sleep(200 * time.Millisecond)
	for k, p := range s.Status().Peer {
		fmt.Printf("server: peer %s relay=%q direct=%q\n", k.ShortString(), p.Relay, p.CurAddr)
	}
	r.report()
	netdev()
	c.Close()
	s.Close()
	r.Close()
}

func serve(file string, plain, refuse bool, other string) {
	if file == "" {
		check(errors.New("serve needs -file"))
	}
	r := startRelay(refuse)
	reg := r.regionFor(plain)
	if other != "" {
		b, err := os.ReadFile(other)
		check(err)
		reg = new(tailcfg.DERPRegion)
		check(json.Unmarshal(b, reg))
	}
	s := newServer(reg)
	v := served{string(s.TailcatAddr()), reg, portOf(r.tls.Listener.Addr()), portOf(r.plain.Listener.Addr()), r.stun.LocalAddr().(*net.UDPAddr).Port,
		r.root}
	b, _ := json.MarshalIndent(v, "", " ")
	check(os.WriteFile(file, append(b, '\n'), 0600))
	fmt.Println("serving; the address is in", file, "- ends when stdin does")
	io.Copy(io.Discard, os.Stdin)
	r.report()
	s.Close()
	r.Close()
}

// echoOnce sends size random bytes and reads them back at the same time.
func echoOnce(c *tailcat.Client, port uint16, size int) error {
	ctx, cancel := context.WithTimeout(context.Background(), 60*time.Second)
	defer cancel()
	t0 := time.Now()
	conn, err := c.DialTCPPort(ctx, port)
	if err != nil {
		return fmt.Errorf("dial %d: %w", port, err)
	}
	defer conn.Close()
	dialed := time.Since(t0)
	conn.SetDeadline(time.Now().Add(60 * time.Second))
	out := make([]byte, size)
	crand.Read(out)
	werr := make(chan error, 1)
	go func() {
		_, err := conn.Write(out)
		if err == nil {
			err = conn.(interface{ CloseWrite() error }).CloseWrite()
		}
		werr <- err
	}()
	in, err := io.ReadAll(conn)
	if err := errors.Join(err, <-werr); err != nil {
		return err
	}
	if !bytes.Equal(in, out) {
		return fmt.Errorf("port %d: echo differs: %d bytes of %d", port, len(in), len(out))
	}
	fmt.Printf("client: port %d sent %d, received %d, sha256 equal=%v, dial %v, total %v\n", port, len(out), len(in),
		sha256.Sum256(in) == sha256.Sum256(out), dialed.Round(time.Millisecond), time.Since(t0).Round(time.Millisecond))
	return nil
}

func path(c *tailcat.Client) {
	for range 5 {
		ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
		p, err := c.DiscoPing(ctx)
		cancel()
		if err != nil {
			fmt.Println("client: disco ping:", err)
			continue
		}
		fmt.Printf("client: disco pong direct=%q relay=%q\n", p.Endpoint, p.DERPRegionCode)
		if p.Endpoint != "" {
			return
		}
		time.Sleep(300 * time.Millisecond)
	}
}

func netdev() {
	b, _ := os.ReadFile("/proc/net/dev")
	fmt.Printf("/proc/net/dev:\n%s", b)
	b, _ = os.ReadFile("/proc/net/route")
	fmt.Printf("/proc/net/route: %d route line(s)\n", max(0, strings.Count(string(b), "\n")-1))
}
