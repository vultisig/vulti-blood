package main

import (
	"bufio"
	"encoding/binary"
	"expvar"
	"fmt"
	"io"
	"log"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"sort"
	"strings"
	"sync"
	"sync/atomic"

	"tailscale.com/derp"
	"tailscale.com/derp/derpserver"
	"tailscale.com/net/stun"
	"tailscale.com/tailcfg"
	"tailscale.com/types/key"
	"tailscale.com/types/logger"
)

// relayIP is where the relay listens: this machine alone, or an address of a namespace's (../libtailcat/netlab.py).
var relayIP = func() string {
	if ip := os.Getenv("VN_RELAY_IP"); ip != "" {
		return ip
	}
	return "127.0.0.1"
}()

// relay is a DERP server and STUN server, on relayIP only.
type relay struct {
	d         *derpserver.Server
	tls       *httptest.Server
	root      string
	plain     *httptest.Server
	tap       net.Listener // plaintext proxy to plain that counts frames
	stun      *net.UDPConn
	stunSeen  atomic.Int64
	derpUp    atomic.Int64 // "Upgrade: DERP"
	wsUp      atomic.Int64 // "Upgrade: websocket"
	refuse    bool         // refuse "Upgrade: DERP" (the WebSocket fallback's case)
	mu        sync.Mutex
	frames    map[string]int // what a relay operator sees, by direction, type and size class
	helloLogs []string
}

func startRelay(refuseDERP bool) *relay {
	r := &relay{frames: map[string]int{}, refuse: refuseDERP}
	r.d = derpserver.New(key.NewNode(), logger.Discard)
	base := http.HandlerFunc(func(w http.ResponseWriter, q *http.Request) {
		if strings.EqualFold(q.Header.Get("Upgrade"), "derp") {
			r.derpUp.Add(1)
			if r.refuse {
				http.Error(w, "refused", http.StatusForbidden)
				return
			}
		}
		derpserver.Handler(r.d).ServeHTTP(w, q)
	})
	ws := derpserver.AddWebSocketSupport(r.d, base)
	h := http.HandlerFunc(func(w http.ResponseWriter, q *http.Request) {
		if strings.EqualFold(q.Header.Get("Upgrade"), "websocket") {
			r.wsUp.Add(1)
		}
		ws.ServeHTTP(w, q)
	})
	quiet := log.New(io.Discard, "", 0)
	r.tls = httptest.NewUnstartedServer(h) // httptest listens on 127.0.0.1
	if relayIP != "127.0.0.1" {
		r.tls.Listener.Close()
		var err error
		port := os.Getenv("VN_RELAY_PORT") // a kept vault's addresses name it: the same in each run (../two/sync.py)
		if port == "" {
			port = "0"
		}
		r.tls.Listener, err = net.Listen("tcp4", relayIP+":"+port)
		check(err)
	}
	r.tls.Config.ErrorLog = quiet
	r.tls.Config.TLSNextProto = noH2
	r.root, r.tls.TLS = relayCert()
	// As Tailscale's own relays do, for the fast start (Server.ModifyTLSConfigToAddMetaCert).
	if os.Getenv("VN_NO_META") == "" {
		c := &r.tls.TLS.Certificates[0]
		c.Certificate = append(c.Certificate, r.d.MetaCert())
	}
	r.tls.StartTLS()
	r.plain = httptest.NewUnstartedServer(h)
	r.plain.Config.ErrorLog = quiet
	r.plain.Start()
	var err error
	r.tap, err = net.Listen("tcp4", "127.0.0.1:0")
	check(err)
	go r.runTap()
	r.stun, err = net.ListenUDP("udp4", &net.UDPAddr{IP: net.ParseIP(relayIP)})
	check(err)
	go func() {
		buf := make([]byte, 2048)
		for {
			n, addr, err := r.stun.ReadFromUDPAddrPort(buf)
			if err != nil {
				return
			}
			if tx, err := stun.ParseBindingRequest(buf[:n]); err == nil {
				r.stunSeen.Add(1)
				r.stun.WriteToUDPAddrPort(stun.Response(tx, addr), addr)
			}
		}
	}()
	return r
}

func (r *relay) region(port int) *tailcfg.DERPRegion {
	return &tailcfg.DERPRegion{RegionID: 1, RegionCode: "local", Nodes: []*tailcfg.DERPNode{{
		Name: "local", RegionID: 1, HostName: relayIP, IPv4: relayIP, IPv6: "none",
		DERPPort: port, STUNPort: r.stun.LocalAddr().(*net.UDPAddr).Port, InsecureForTests: true,
	}}}
}

func portOf(a net.Addr) int { return a.(*net.TCPAddr).Port }

func (r *relay) Close() {
	r.stun.Close()
	r.tap.Close()
	r.d.Close()
	r.tls.CloseClientConnections()
	r.plain.CloseClientConnections()
}

func (r *relay) runTap() {
	for {
		c, err := r.tap.Accept()
		if err != nil {
			return
		}
		go func() {
			defer c.Close()
			up, err := net.Dial("tcp4", r.plain.Listener.Addr().String())
			if err != nil {
				return
			}
			defer up.Close()
			go r.pump("client>relay", up, c)
			r.pump("relay>client", c, up)
		}()
	}
}

// pump copies src to dst, reading the HTTP head and then the DERP frames.
func (r *relay) pump(dir string, dst io.WriteCloser, src io.Reader) {
	defer dst.Close()
	br := bufio.NewReaderSize(io.TeeReader(src, dst), 64)
	var head []string
	for {
		line, err := br.ReadString('\n')
		if err != nil {
			return
		}
		if line = strings.TrimRight(line, "\r\n"); line == "" {
			break
		}
		if k, _, ok := strings.Cut(line, ": "); ok && (k == "Host" || k == "Derp-Public-Key") {
			line = k + ": ..."
		}
		head = append(head, line)
	}
	r.mu.Lock()
	r.helloLogs = append(r.helloLogs, dir+" "+strings.Join(head, " | "))
	r.mu.Unlock()
	if len(head) > 0 && !strings.Contains(strings.Join(head, "|"), "DERP") {
		io.Copy(io.Discard, br)
		return
	}
	for {
		var h [5]byte
		if _, err := io.ReadFull(br, h[:]); err != nil {
			return
		}
		b := make([]byte, binary.BigEndian.Uint32(h[1:]))
		if _, err := io.ReadFull(br, b); err != nil {
			return
		}
		what := fmt.Sprintf("%s frame 0x%02x", dir, h[0])
		switch t := derp.FrameType(h[0]); t {
		case derp.FrameSendPacket, derp.FrameRecvPacket:
			if len(b) >= 32 {
				what += " " + classify(b[32:])
			}
		default:
			what += fmt.Sprintf(" len=%d", len(b))
		}
		r.mu.Lock()
		r.frames[what]++
		r.mu.Unlock()
	}
}

// classify says what a relayed packet is, from its clear bytes alone.
func classify(p []byte) string {
	switch {
	case len(p) >= 5 && string(p[:4]) == "meow":
		return fmt.Sprintf("meow type=%d len=%d", p[4], len(p))
	case len(p) >= 62 && string(p[:6]) == "TS💬":
		return fmt.Sprintf("disco inner=%d", len(p)-6-32-24-16)
	case len(p) >= 4 && p[1]|p[2]|p[3] == 0 && p[0] >= 1 && p[0] <= 4:
		if p[0] == 4 {
			switch {
			case len(p) == 32:
				return "WG type=4 keepalive len=32"
			case len(p) >= 1200:
				return fmt.Sprintf("WG type=4 full len=%d", len(p))
			}
			return "WG type=4 other"
		}
		return fmt.Sprintf("WG type=%d len=%d", p[0], len(p))
	}
	return fmt.Sprintf("unknown len=%d", len(p))
}

func (r *relay) report() {
	r.mu.Lock()
	defer r.mu.Unlock()
	fmt.Printf("relay: DERP upgrades=%d websocket upgrades=%d STUN requests=%d\n", r.derpUp.Load(), r.wsUp.Load(), r.stunSeen.Load())
	if m, ok := expvar.Get("derp_packets_dropped").(interface{ WritePrometheus(io.Writer, string) }); ok {
		var b strings.Builder
		m.WritePrometheus(&b, "dropped")
		for _, l := range strings.Split(b.String(), "\n") {
			if l != "" && l[0] != '#' && !strings.HasSuffix(l, " 0") {
				fmt.Println("relay:", l)
			}
		}
	}
	for _, l := range r.helloLogs {
		fmt.Println("  http:", l)
	}
	var ks []string
	for k := range r.frames {
		ks = append(ks, k)
	}
	sort.Strings(ks)
	for _, k := range ks {
		fmt.Printf("  %6d  %s\n", r.frames[k], k)
	}
}
