package main

import (
	"bufio"
	"bytes"
	"context"
	"encoding/binary"
	"fmt"
	"net"
	"net/http"
	"sort"
	"strings"
	"time"
	"unicode/utf8"

	"go4.org/mem"
	"golang.org/x/crypto/nacl/box"
	"golang.org/x/crypto/nacl/secretbox"
	"tailscale.com/derp"
	"tailscale.com/derp/derphttp"
	"tailscale.com/net/netmon"
	"tailscale.com/types/key"
	"tailscale.com/types/logger"
)

// deaf is a connection that only remembers what was written.
type deaf struct{ bytes.Buffer }

func (*deaf) Close() error                     { return nil }
func (*deaf) LocalAddr() net.Addr              { return &net.TCPAddr{} }
func (*deaf) SetDeadline(time.Time) error      { return nil }
func (*deaf) SetReadDeadline(time.Time) error  { return nil }
func (*deaf) SetWriteDeadline(time.Time) error { return nil }

type how int

const (
	waiting  how = iota // all of it taken, more is expected
	httpBad             // no HTTP answer
	refused             // an answer, not 101
	dead                // derp.Client gave up
	panicked            // derp.Client took the program with it
)

type heard struct {
	how    how
	status int
	why    string
	sent   []byte
	events []byte
	ready  bool // server info came, and with no limit on sending
	client *derp.Client
	conn   *deaf
}

// goRun is what derphttp's and derp's client make of a relay's stream: the
// steps of derphttp.Client.connectLocked, then Recv until it ends, pings
// answered as magicsock does.
func goRun(private key.NodePrivate, app string, stream []byte) (h heard) {
	c := &deaf{}
	h.conn = c
	defer func() {
		if e := recover(); e != nil {
			h.how, h.why = panicked, fmt.Sprint(e)
		}
		h.sent = bytes.Clone(c.Bytes())
	}()
	brw := bufio.NewReadWriter(bufio.NewReader(bytes.NewReader(stream)), bufio.NewWriter(c))
	req, err := http.NewRequest("GET", "http://relay.example/derp", nil)
	check(err)
	resp, err := http.ReadResponse(brw.Reader, req)
	eof := func(err error) bool { return strings.Contains(err.Error(), "EOF") }
	if err != nil {
		h.why = err.Error()
		if !eof(err) {
			h.how = httpBad
		}
		return
	}
	if resp.StatusCode != 101 {
		h.how, h.status = refused, resp.StatusCode
		return
	}
	dc, err := derp.NewClient(private, c, brw, logger.Discard, derp.CanAckPings(true), derp.AppName(app))
	if err != nil {
		h.why = err.Error()
		if !eof(err) {
			h.how = dead
		}
		return
	}
	h.client = dc
	for {
		m, err := dc.Recv()
		if err != nil {
			h.why = err.Error()
			if !eof(err) {
				h.how = dead
			}
			return
		}
		e := &h.events
		switch m := m.(type) {
		case derp.ServerInfoMessage:
			*e = append(*e, 'R')
			*e = binary.BigEndian.AppendUint64(*e, uint64(m.TokenBucketBytesPerSecond))
			*e = binary.BigEndian.AppendUint64(*e, uint64(m.TokenBucketBytesBurst))
			h.ready = m.TokenBucketBytesPerSecond == 0
		case derp.ReceivedPacket:
			*e = m.Source.AppendTo(append(*e, 'P'))
			*e = append(binary.BigEndian.AppendUint32(*e, uint32(len(m.Data))), m.Data...)
		case derp.PeerGoneMessage:
			*e = append(m.Peer.AppendTo(append(*e, 'G')), byte(m.Reason))
		case derp.PingMessage:
			check(dc.SendPong(m))
		case derp.PongMessage:
			*e = append(append(*e, 'O'), m[:]...)
		case derp.HealthMessage:
			*e = append(*e, 'H')
			*e = append(binary.BigEndian.AppendUint32(*e, uint32(len(m.Problem))), m.Problem...)
		case derp.ServerRestartingMessage:
			*e = append(*e, 'S')
			*e = binary.BigEndian.AppendUint32(*e, uint32(m.ReconnectIn/time.Millisecond))
			*e = binary.BigEndian.AppendUint32(*e, uint32(m.TryFor/time.Millisecond))
		}
	}
}

func frame(b []byte, kind byte, body ...[]byte) []byte { return op(b, kind, body...) }

var heads = []string{
	"HTTP/1.1 101 Switching Protocols\r\nUpgrade: DERP\r\nConnection: Upgrade\r\nDerp-Version: 2\r\nDerp-Public-Key: 00\r\n\r\n",
	"HTTP/1.1 101 Switching Protocols\r\nUpgrade: DERP\r\nConnection: Upgrade\r\n\r\n",
	"HTTP/1.1 101 \r\n\r\n",
	"HTTP/1.1 101\r\nX-Proxy:\tone; two=\"three\"\r\nServer: \xc3\xa9\r\n\r\n",
	"HTTP/1.0 101 OK\r\nDate: now\r\n\r\n",
}

var otherHeads = []string{
	"HTTP/1.1 426 Upgrade Required\r\nContent-Length: 2\r\n\r\nno",
	"HTTP/1.1 403 Forbidden\r\n\r\nrefused",
	"HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n0\r\n\r\n",
	"HTTP/1.1 502 Bad Gateway\r\nContent-Length: 0\r\n\r\n",
	"HTTP/1.1 101 Switching\nUpgrade: DERP\n\n",
	"HTTP/1.1 101 x\r\nUpgrade: DERP\r\n folded\r\n\r\n",
	"HTTP/1.1 101 x\r\nUpgrade : DERP\r\n\r\n",
	"HTTP/1.1 101 x\r\nno colon\r\n\r\n",
	"HTTP/1.1 101 x\r\nContent-Length: 5\r\nContent-Length: 6\r\n\r\n",
	"HTTP/2.0 101 x\r\n\r\n",
	"HTTP/1.1  101 x\r\n\r\n",
	"ICY 101 OK\r\n\r\n",
	"SSH-2.0-OpenSSH_9.6\r\n",
}

// notUTF8: a server info of the last stream was not.
var notUTF8 bool

// goodHead: its HTTP answer is one of `heads`, undamaged.
var goodHead bool

var infos = []string{
	`{"version":2}`, `{"version":2}`, `{"version":2}`, `{}`, `null`, `{"Version":2}`, `{"version":3,"new":[1,{"a":null}],"x":"\u00e9\n"}`,
	`{"version":2,"TokenBucketBytesPerSecond":100000,"TokenBucketBytesBurst":20000}`,
	`{"tokenbucketbytesburst":1,"TOKENBUCKETBYTESPERSECOND":-3}`, ` { "version" : 2 , "TokenBucketBytesBurst" : null } `,
	`{"version":2,"version":4,"TokenBucketBytesBurst":7,"TokenBucketBytesBurst":-0}`, `{"\u0076ersion":2,"TokenBucketBytesBurst":9223372036854775807}`,
	`{"version":"2"}`, `{"version":2.0}`, `{"version":2e0}`, `{"version":true}`, `{"version":{}}`, `{"version":[]}`, `{"version":9223372036854775808}`,
	`[]`, `2`, `"x"`, `true`, ``, ` `, `{`, `{"version":2}}`, `{"version":2,}`, `{"version":02}`, `{"\ud800":"\udc00x","version":2}`, `{"a":"\q"}`, `{'version':2}`, `{"version" 2}`,
}

func (r rng) frameLen() int {
	switch r.IntN(12) {
	case 0, 1, 2:
		return []int{0, 1, 7, 8, 9, 31, 32, 33, 34, 39, 40, 41, 65535, 65536, 65567, 65568}[r.IntN(16)]
	case 3:
		return r.IntN(5000)
	}
	return r.IntN(120)
}

var kinds = []byte{0x05, 0x05, 0x05, 0x06, 0x08, 0x08, 0x12, 0x12, 0x13, 0x14, 0x15, 0x01, 0x02, 0x03, 0x04, 0x07, 0x09, 0x0a, 0x10, 0x11, 0x00, 0x7f, 0xff}

// stream makes what a relay might say to `public`, and damages some.
func (r rng) stream(private, public []byte) []byte {
	var b []byte
	notUTF8, goodHead = false, true
	if r.IntN(12) == 0 {
		goodHead = false
		b = append(b, otherHeads[r.IntN(len(otherHeads))]...)
	} else {
		b = append(b, heads[r.IntN(len(heads))]...)
	}
	relay := r.bytes(32)
	if r.IntN(12) == 0 {
		copy(relay, oddPoints[r.IntN(len(oddPoints))])
	}
	greet := append([]byte(derp.Magic), relay...)
	if r.IntN(6) == 0 {
		greet = append(greet, r.bytes([]int{1, 10, 984, 985, 2000}[r.IntN(5)])...)
	}
	b = frame(b, 1, greet)
	var shared [32]byte
	box.Precompute(&shared, a32(relay), a32(private))
	if r.IntN(25) == 0 {
		shared[r.IntN(32)] ^= 1 // whoever holds another key
	}
	info := func() {
		nonce, json := r.bytes(24), []byte(infos[r.IntN(len(infos))])
		if r.IntN(4) != 0 {
			json = []byte(infos[0])
		}
		if r.IntN(25) == 0 && len(json) > 0 {
			json[r.IntN(len(json))] = " {}[]:,\"\\012ex\x00\xff"[r.IntN(16)]
		}
		notUTF8 = notUTF8 || !utf8.Valid(json)
		b = frame(b, 3, nonce, secretbox.Seal(nil, json, a24(nonce), &shared))
	}
	if r.IntN(40) != 0 {
		info()
	}
	for range r.IntN(12) {
		if r.IntN(25) == 0 {
			info()
			continue
		}
		b = frame(b, kinds[r.IntN(len(kinds))], r.bytes(r.frameLen()))
	}
	if r.IntN(60) == 0 { // over a limit: ours, or both
		n := []int{65569, 70000, 1 << 20, 1<<20 + 1, 1 << 31, 1<<32 - 1}[r.IntN(6)]
		b = binary.BigEndian.AppendUint32(append(b, kinds[r.IntN(len(kinds))]), uint32(n))
		if n <= 1<<20 && r.IntN(2) == 0 {
			b = frame(append(b, make([]byte, n)...), 0x12, r.bytes(8))
		}
	}
	if r.IntN(2) == 0 {
		return b
	}
	goodHead = false
	for range 1 + r.IntN(3) {
		at := r.IntN(len(b))
		if r.IntN(3) == 0 {
			at = r.IntN(min(len(b), 260))
		}
		switch r.IntN(6) {
		case 0:
			b = b[:at+1]
		case 1:
			b = append(b[:at:at], b[at+1:]...)
		case 2:
			b = append(append(b[:at:at], r.bytes(1+r.IntN(9))...), b[at:]...)
		case 3:
			b[at] = "\r\n: \x00H1\xff"[r.IntN(8)]
		default:
			b[at] ^= 1 << r.IntN(8)
		}
	}
	return b
}

// cut makes the script in which the stream comes in pieces.
func (r rng) cut(stream []byte) []byte {
	var s []byte
	most := []int{1, 7, 60, 1500, 1 << 20}[r.IntN(5)]
	if len(stream) > 20000 {
		most = max(most, 1500)
	}
	for len(stream) > 0 {
		k := min(len(stream), 1+r.IntN(most))
		s = op(s, 'r', stream[:k])
		stream = stream[k:]
	}
	return s
}

const (
	badKey, badAnswer, badGreeting, badInfo, tooLong = 3, 4, 5, 6, 7
)

// overOurs: a frame that Blood does not keep and Go does, before any other end.
func overOurs(stream []byte) bool {
	_, b, _ := bytes.Cut(stream, []byte("\r\n\r\n"))
	for len(b) >= 5 {
		l := int(binary.BigEndian.Uint32(b[1:]))
		if (b[0] == 3 || b[0] == 5 || b[0] == 0x14) && l > 65568 && l <= 1<<20 {
			return true
		}
		if len(b) < 5+l {
			return false
		}
		b = b[5+l:]
	}
	return false
}

func (r rng) app() string {
	switch r.IntN(4) {
	case 0:
		return "tailcat-client"
	case 1:
		return "tailcat-server"
	case 2:
		return ""
	}
	b := r.bytes(r.IntN(33))
	for i := range b {
		b[i] = ' ' + b[i]%95
		if r.IntN(4) == 0 {
			b[i] = `<>&"\/`[r.IntN(6)]
		}
	}
	return string(b)
}

func streams(seed uint64, rounds int) {
	r := newRng(seed)
	room := make([]byte, 8<<20)
	count := map[string]int{}
	var bytesIn, events, sends int
	for i := range rounds {
		raw := r.bytes(32)
		private := key.NodePrivateFromRaw32(mem.B(raw))
		pub := private.Public()
		app := r.app()
		stream := r.stream(raw, pub.AppendTo(nil))
		bytesIn += len(stream)
		g := goRun(private, app, stream)
		// Go's nonce is random: taken from what it sent, the rest must be equal.
		nonce := r.bytes(24)
		if len(g.sent) >= 61 {
			copy(nonce, g.sent[37:61])
		}
		script := r.cut(stream)
		type packet struct {
			to   []byte
			data []byte
		}
		var out []packet
		if g.ready {
			for range r.IntN(3) {
				out = append(out, packet{r.bytes(32), r.bytes(r.frameLen())})
			}
			if r.IntN(50) == 0 {
				out = append(out, packet{r.bytes(32), r.bytes(65537)})
			}
		}
		for _, x := range out {
			script = op(script, 's', x.to, x.data)
		}
		if g.ready {
			script = op(script, 'p', nonce[:8])
		}
		host := "relay.example"
		b := bRun(host, raw, app, nonce, script, room)
		request := "GET /derp HTTP/1.1\r\nHost: " + host + "\r\nUser-Agent: Go-http-client/1.1\r\nConnection: Upgrade\r\nUpgrade: DERP\r\n\r\n"
		sent, ok := bytes.CutPrefix(b.sent, []byte(request))
		if !ok {
			wrong("round %d: the request", i)
		}
		events += len(b.events)
		same := func(g heard) bool { return bytes.Equal(g.sent, sent) && bytes.Equal(g.events, b.events) }
		class := "?"
		switch {
		case g.how == httpBad && strings.Contains(g.why, "Content-Length"):
			// A body's headers, which a 101 does not have (RFC 9110, 15.2).
			class = "101 with two Content-Lengths, which Go refuses"
		case b.code == 0 && g.how == waiting:
			class = "read to the end by both"
			if g.ready {
				failed := 0
				g.conn.Reset()
				for _, x := range out {
					if g.client.Send(key.NodePublicFromRaw32(mem.B(x.to)), x.data) != nil {
						failed++
					}
					sends++
				}
				check(g.client.SendPing([8]byte(nonce[:8])))
				g.sent = append(g.sent, g.conn.Bytes()...)
				if failed != int(b.failed) {
					wrong("round %d: sends that fail: Go %d, Blood %d", i, failed, b.failed)
				}
			}
			if !same(g) {
				wrong("round %d: another reading of a stream of %d bytes: sent %d and %d, events %d and %d", i, len(stream), len(g.sent), len(sent), len(g.events), len(b.events))
			}
		case b.code == badKey && g.how == panicked:
			class = "zero relay key: refused, Go panics"
			if len(sent) != 0 {
				wrong("round %d: sent to a zero key", i)
			}
		case b.code == badAnswer && (g.how == httpBad || g.how == waiting && g.sent == nil):
			class = "no HTTP answer to both, or to us at once"
		case b.code == badAnswer:
			class = "HTTP answer stricter than Go's"
			if goodHead {
				wrong("round %d: a good answer refused", i)
			}
			if len(sent) != 0 || len(b.events) != 0 {
				wrong("round %d: something came of a bad answer", i)
			}
		case b.code >= 1000:
			class = "refused by status"
			if g.how != refused {
				g = goRun(private, app, append(bytes.Clone(stream), "\r\n\r\n"...))
			}
			if g.how == httpBad {
				class = "refused by status, other lines bad to Go"
			} else if g.how != refused || g.status != int(b.code)-1000 {
				wrong("round %d: status %d, Go %d", i, b.code-1000, g.status)
			}
		case b.code == tooLong && overOurs(stream):
			class = "frame over 64 KiB, which Go takes"
			if !bytes.HasPrefix(g.events, b.events) {
				wrong("round %d: another reading before a long frame: %d and %d bytes of events; Go %d: %s", i, len(g.events), len(b.events), g.how, g.why)
			}
		case b.code == badInfo && notUTF8 && len(g.events) > len(b.events):
			class = "server info that is not UTF-8, which Go takes"
			if !bytes.HasPrefix(g.events, b.events) || !bytes.HasPrefix(g.sent, sent) {
				wrong("round %d: another reading before such a server info", i)
			}
		case b.code >= badGreeting && b.code <= tooLong && g.how == dead:
			class = fmt.Sprintf("dead for both, %s", map[uint32]string{badGreeting: "greeting", badInfo: "server info", tooLong: "length"}[b.code])
			if !same(g) {
				wrong("round %d: another reading before the end", i)
			}
		case b.code >= badGreeting && b.code <= tooLong && g.how == waiting:
			class = "refused at a frame's header, Go when it is all there"
			g2 := goRun(private, app, append(bytes.Clone(stream), make([]byte, 1<<20+1)...))
			if g2.how != dead || !bytes.Equal(g2.events, b.events) {
				wrong("round %d: code %d, Go goes on: %d %s, events %d and %d", i, b.code, g2.how, g2.why, len(g2.events), len(b.events))
			}
		case b.code == 0 && g.how == httpBad && len(sent) == 0:
			// The stream ended inside a line, which Go then judges as it is.
			class = "HTTP answer cut short, bad to both"
			if b2 := bRun(host, raw, app, nonce, op(script, 'r', []byte("\r\n\r\n")), room); b2.code != badAnswer && b2.code < 1000 {
				wrong("round %d: Go refuses the answer: %s", i, g.why)
			}
		default:
			wrong("round %d: Blood ended with %d, Go with %d (%s)", i, b.code, g.how, g.why)
		}
		count[class]++
	}
	fmt.Printf("stream seed %d: %d streams, %d bytes in, %d bytes of events, %d packets sent; %d mismatches\n", seed, rounds, bytesIn, events, sends, bad)
	var ks []string
	for k := range count {
		ks = append(ks, k)
	}
	sort.Strings(ks)
	for _, k := range ks {
		fmt.Printf("  %7d  %s\n", count[k], k)
	}
}

// requests compares the HTTP request with the one derphttp's client writes
// into a pipe, for several hosts, and what New refuses. No network.
func requests() {
	room := make([]byte, 1<<16)
	r := newRng(1)
	same := 0
	for _, host := range []string{"relay.example", "relay.example:3340", "127.0.0.1", "127.0.0.1:80", "[::1]:3340", "derp7a.example"} {
		private := key.NewNode()
		c, err := derphttp.NewClient(private, "http://"+host+"/derp", logger.Discard, netmon.NewStatic())
		check(err)
		ours, theirs := net.Pipe()
		c.SetURLDialer(func(context.Context, string, string) (net.Conn, error) { return theirs, nil })
		go c.Connect(context.Background())
		br := bufio.NewReader(ours)
		var got []byte
		for !bytes.HasSuffix(got, []byte("\r\n\r\n")) {
			line, err := br.ReadBytes('\n')
			check(err)
			got = append(got, line...)
		}
		ours.Close()
		c.Close()
		b := bRun(host, r.bytes(32), "", r.bytes(24), nil, room)
		if b.code != 0 || !bytes.Equal(b.sent, got) {
			wrong("the request for %s", host)
		}
		same++
	}
	names := 0
	for range 3000 {
		name := r.bytes(r.IntN(40))
		for i := range name {
			name[i] &= 0x7f
			if r.IntN(12) != 0 {
				name[i] = 'a' + name[i]%26
			}
		}
		want := derp.ValidAppName(string(name))
		if got := bRun("h", r.bytes(32), string(name), r.bytes(24), nil, room).code == 0; got != want {
			wrong("app name of %d bytes: Go %v", len(name), want)
		}
		names++
	}
	fmt.Printf("request: equal to derphttp's for %d hosts; %d app names judged alike; %d mismatches\n", same, names, bad)
}
