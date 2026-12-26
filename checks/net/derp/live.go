package main

import (
	"bufio"
	"bytes"
	"context"
	"encoding/hex"
	"fmt"
	"io"
	"log"
	"math/rand/v2"
	"net"
	"net/http"
	"net/http/httptest"
	"os/exec"
	"strings"
	"time"

	"go4.org/mem"
	"tailscale.com/derp"
	"tailscale.com/derp/derphttp"
	"tailscale.com/derp/derpserver"
	"tailscale.com/net/netmon"
	"tailscale.com/types/key"
	"tailscale.com/types/logger"
)

const liveRounds = 400 // as in derp/tool.blood

// loopbackOnly stops the program where another interface than lo is.
func loopbackOnly() {
	ifs, err := net.Interfaces()
	check(err)
	for _, i := range ifs {
		if i.Flags&net.FlagLoopback == 0 {
			panic("interface " + i.Name + " exists: run under ../tailcat-peer/loopback.sh")
		}
	}
}

// size and bytes of a Go client's round i: the same edges as in tool.blood.
func liveSize(r *rand.Rand, i int) int {
	edges := []int{0, 1, 2, 31, 32, 33, 1023, 1024, 1280, 1312, 4091, 4096, 16384, 32768, 65495, 65499, 65500, 65531, 65535, 65536}
	if i < len(edges) {
		return edges[i]
	}
	return r.IntN(65537)
}

type result struct {
	packets, bytes int
	err            error
}

func goClient(url, app string) (*derphttp.Client, key.NodePublic) {
	private := key.NewNode()
	c, err := derphttp.NewClient(private, url, logger.Discard, netmon.NewStatic())
	check(err)
	c.SetCanAckPings(true)
	c.AppName = app
	check(c.Connect(context.Background()))
	return c, private.Public()
}

// goEcho sends back all it gets until its first peer is gone.
func goEcho(c *derphttp.Client) (r result) {
	var first key.NodePublic
	for {
		m, err := c.Recv()
		if err != nil {
			r.err = err
			return
		}
		switch m := m.(type) {
		case derp.ReceivedPacket:
			if first.IsZero() {
				first = m.Source
			}
			r.packets++
			r.bytes += len(m.Data)
			if err := c.Send(m.Source, bytes.Clone(m.Data)); err != nil {
				r.err = err
				return
			}
		case derp.PeerGoneMessage:
			if m.Peer == first {
				return
			}
		}
	}
}

func goPing(c *derphttp.Client, to key.NodePublic, seed uint64) (r result) {
	rnd := newRng(seed)
	for i := range liveRounds {
		data := rnd.bytes(liveSize(rnd.Rand, i))
		if r.err = c.Send(to, data); r.err != nil {
			return
		}
		for {
			m, err := c.Recv()
			if err != nil {
				r.err = err
				return
			}
			p, ok := m.(derp.ReceivedPacket)
			if !ok {
				continue
			}
			if p.Source != to || !bytes.Equal(p.Data, data) {
				r.err = fmt.Errorf("round %d: another packet than sent", i)
				return
			}
			break
		}
		r.packets++
		r.bytes += len(data)
	}
	return
}

// blood is derp.tool running.
type blood struct {
	cmd *exec.Cmd
	out *bufio.Reader
	key key.NodePublic
}

func startBlood(tool string, args ...string) *blood {
	b := &blood{cmd: exec.Command(tool, args...)}
	pipe, err := b.cmd.StdoutPipe()
	check(err)
	b.out = bufio.NewReader(pipe)
	check(b.cmd.Start())
	time.AfterFunc(40*time.Second, func() { b.cmd.Process.Kill() })
	return b
}

func (b *blood) line() string {
	s, _ := b.out.ReadString('\n')
	return strings.TrimSpace(s)
}

func (b *blood) ready() {
	l := b.line()
	h, ok := strings.CutPrefix(l, "ready ")
	raw, err := hex.DecodeString(h)
	if !ok || err != nil || len(raw) != 32 {
		wrong("the Blood client is not ready: %q", l)
		return
	}
	b.key = key.NodePublicFromRaw32(mem.B(raw))
}

func (b *blood) end() (r result) {
	l := b.line()
	if _, err := fmt.Sscanf(l, "done %d %d", &r.packets, &r.bytes); err != nil {
		r.err = fmt.Errorf("it said %q", l)
	}
	if err := b.cmd.Wait(); err != nil && r.err == nil {
		r.err = err
	}
	return
}

func live(tool string) {
	loopbackOnly()
	private := key.NewNode()
	s := derpserver.New(private, logger.Discard)
	mesh := strings.Repeat("5a", 32)
	check(s.SetMeshKey(mesh))
	h := httptest.NewUnstartedServer(derpserver.Handler(s))
	h.Config.ErrorLog = log.New(io.Discard, "", 0)
	h.Start()
	port := h.Listener.Addr().(*net.TCPAddr).Port
	url := fmt.Sprintf("http://127.0.0.1:%d/derp", port)
	at := fmt.Sprint(port)

	// A member of the relay's mesh is told of every client, with its app name:
	// what the relay itself read in our client info.
	names := make(chan string, 64)
	watch, err := derphttp.NewClient(key.NewNode(), url, logger.Discard, netmon.NewStatic())
	check(err)
	watch.MeshKey, err = key.ParseDERPMesh(mesh)
	check(err)
	watch.WatchConnectionChanges = true
	go func() {
		for {
			m, err := watch.Recv()
			if err != nil {
				return
			}
			if m, ok := m.(derp.PeerPresentMessage); ok {
				names <- m.AppName
			}
		}
	}()
	time.Sleep(200 * time.Millisecond)

	report := func(what string, ping, echo result, start time.Time) {
		if ping.err != nil || echo.err != nil || ping.packets != liveRounds || ping != echo {
			wrong("%s: ping %+v, echo %+v", what, ping, echo)
		}
		fmt.Printf("live: %-28s %d packets, %d bytes each way, %d ms\n", what, ping.packets, ping.bytes, time.Since(start).Milliseconds())
	}
	for seed := uint64(1); seed <= 2; seed++ {
		sd := fmt.Sprint(seed)
		t := time.Now()
		e := startBlood(tool, "echo", at)
		e.ready()
		b := startBlood(tool, "ping", at, e.key.UntypedHexString(), sd)
		b.ready()
		report("Blood to Blood and back", b.end(), e.end(), t)

		t = time.Now()
		e = startBlood(tool, "echo", at)
		e.ready()
		c, _ := goClient(url, "go")
		r := goPing(c, e.key, seed)
		c.Close()
		report("Go to Blood and back", r, e.end(), t)

		t = time.Now()
		c, k := goClient(url, "go")
		done := make(chan result)
		go func() { done <- goEcho(c) }()
		b = startBlood(tool, "ping", at, k.UntypedHexString(), sd)
		b.ready()
		r = b.end()
		report("Blood to Go and back", r, <-done, t)
		c.Close()

		t = time.Now()
		c, k = goClient(url, "go")
		go func() { done <- goEcho(c) }()
		c2, _ := goClient(url, "go")
		r = goPing(c2, k, seed)
		c2.Close()
		report("Go to Go and back (control)", r, <-done, t)
		c.Close()
	}
	// The relay itself says that it opened our client info, and what was in it.
	said := map[string]int{}
	time.Sleep(200 * time.Millisecond)
	for len(names) > 0 {
		said[<-names]++
	}
	for _, app := range []string{"tailcat-client", "tailcat-server"} {
		n := said[app]
		fmt.Printf("live: the relay read the client info of %d x %s\n", n, app)
		if n != 4 {
			wrong("%d client infos of %s", n, app)
		}
	}

	// Refusals, on real sockets: a relay between that names another key, one
	// that damages the box, one that is no relay, and a peer that is not there.
	for _, x := range []struct{ what, want string }{
		{"wrong key", "failed Error.BadInfo"}, {"damaged box", "failed Error.BadInfo"}, {"zero key", "failed Error.BadKey"},
	} {
		b := startBlood(tool, "echo", fmt.Sprint(between(port, x.what)))
		l := b.line()
		b.cmd.Wait()
		if !strings.HasPrefix(l, x.want) && !strings.Contains(l, strings.TrimPrefix(x.want, "failed Error.")) {
			wrong("%s: the Blood client said %q", x.what, l)
		}
		fmt.Printf("live: %s: %s\n", x.what, l)
	}
	plain := httptest.NewServer(http.NotFoundHandler())
	b := startBlood(tool, "echo", fmt.Sprint(plain.Listener.Addr().(*net.TCPAddr).Port))
	l := b.line()
	b.cmd.Wait()
	if !strings.Contains(l, "404") {
		wrong("no relay: the Blood client said %q", l)
	}
	fmt.Printf("live: no relay: %s\n", l)
	watch.Close()
	h.CloseClientConnections()
	s.Close()
	fmt.Printf("live: %d mismatches\n", bad)
}

// between is a proxy to the relay that changes what it says at one place.
func between(port int, what string) int {
	l, err := net.Listen("tcp4", "127.0.0.1:0")
	check(err)
	go func() {
		c, err := l.Accept()
		check(err)
		up, err := net.Dial("tcp4", fmt.Sprintf("127.0.0.1:%d", port))
		check(err)
		go func() { io.Copy(up, c); up.Close() }()
		br := bufio.NewReader(up)
		for {
			line, err := br.ReadBytes('\n')
			check(err)
			c.Write(line)
			if string(line) == "\r\n" {
				break
			}
		}
		for {
			head := make([]byte, 5)
			if _, err := io.ReadFull(br, head); err != nil {
				c.Close()
				return
			}
			body := make([]byte, int(head[3])<<8|int(head[4]))
			io.ReadFull(br, body)
			switch {
			case head[0] == 1 && what == "wrong key":
				other := key.NewNode().Public()
				copy(body[8:], other.AppendTo(nil))
			case head[0] == 1 && what == "zero key":
				clear(body[8:])
			case head[0] == 3:
				body[len(body)-1] ^= 1
			}
			c.Write(append(head, body...))
			// With another key the relay cannot open our info, and hangs up;
			// so the proxy, who has no key either, makes up a server info.
			if head[0] == 1 && what == "wrong key" {
				c.Write(op(nil, 3, make([]byte, 24+16+13)))
			}
		}
	}()
	return l.Addr().(*net.TCPAddr).Port
}
