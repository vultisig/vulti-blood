package main

import (
	"bytes"
	"container/heap"
	"fmt"
	"runtime"
	"sync"
	"time"

	"gvisor.dev/gvisor/pkg/buffer"
	"gvisor.dev/gvisor/pkg/tcpip"
	"gvisor.dev/gvisor/pkg/tcpip/header"
	"gvisor.dev/gvisor/pkg/tcpip/link/channel"
	"gvisor.dev/gvisor/pkg/tcpip/network/ipv6"
	"gvisor.dev/gvisor/pkg/tcpip/stack"
	"gvisor.dev/gvisor/pkg/tcpip/transport/tcp"
	"gvisor.dev/gvisor/pkg/waiter"
)

// clock is gVisor's time: it stands still until the harness moves it. gVisor
// has one (faketime), but that does not say when it is due next.
type clock struct {
	mu  sync.Mutex
	now int64
	q   timers
}

type timer struct {
	c  *clock
	f  func()
	at int64
	i  int // -1: not waiting
}

type timers []*timer

func (q timers) Len() int           { return len(q) }
func (q timers) Less(i, j int) bool { return q[i].at < q[j].at }
func (q timers) Swap(i, j int)      { q[i], q[j] = q[j], q[i]; q[i].i, q[j].i = i, j }
func (q *timers) Push(x any)        { t := x.(*timer); t.i = len(*q); *q = append(*q, t) }
func (q *timers) Pop() any {
	t := (*q)[len(*q)-1]
	*q = (*q)[:len(*q)-1]
	t.i = -1
	return t
}

func (c *clock) Now() time.Time { c.mu.Lock(); defer c.mu.Unlock(); return time.Unix(0, c.now) }
func (c *clock) NowMonotonic() tcpip.MonotonicTime {
	c.mu.Lock()
	defer c.mu.Unlock()
	var t tcpip.MonotonicTime
	return t.Add(time.Duration(c.now))
}
func (c *clock) AfterFunc(d time.Duration, f func()) tcpip.Timer {
	t := &timer{c: c, f: f, i: -1}
	t.Reset(d)
	return t
}
func (t *timer) Stop() bool {
	t.c.mu.Lock()
	defer t.c.mu.Unlock()
	if t.i < 0 {
		return false
	}
	heap.Remove(&t.c.q, t.i)
	return true
}
func (t *timer) Reset(d time.Duration) {
	t.c.mu.Lock()
	defer t.c.mu.Unlock()
	t.at = t.c.now + max(int64(d), 0)
	if t.i >= 0 {
		heap.Fix(&t.c.q, t.i)
	} else {
		heap.Push(&t.c.q, t)
	}
}

// to moves the clock and runs what is due.
func (c *clock) to(now int64) {
	for {
		c.mu.Lock()
		if len(c.q) == 0 || c.q[0].at > now {
			c.now = max(c.now, now)
			c.mu.Unlock()
			return
		}
		t := heap.Pop(&c.q).(*timer)
		c.now = max(c.now, t.at)
		c.mu.Unlock()
		t.f()
		settle()
	}
}

func (c *clock) next() int64 {
	c.mu.Lock()
	defer c.mu.Unlock()
	if len(c.q) == 0 {
		return never
	}
	return c.q[0].at
}

// settle lets gVisor's goroutines do all they can. With GOMAXPROCS(1) those
// that were woken run before this one comes back.
func settle() {
	for range 4 {
		runtime.Gosched()
	}
}

type gvisorHost struct {
	s     *stack.Stack
	ep    *channel.Endpoint
	clock *clock // nil: the real time
	mu    sync.Mutex
	ports map[uint16]bool
	ready map[uint16][]*gvisorConn
	addr  tcpip.Address
}

func must(err tcpip.Error) {
	if err != nil {
		panic(err.String())
	}
}

// newGvisor is set up as tailscale's wgengine/netstack (Create, setTCPBufSizes)
// and tailcat (newNetstack) do: CUBIC, RACK off, SACK on, buffers to 8 and
// 6 MiB, TIME-WAIT 5 s, and connections taken by a forwarder.
func newGvisor(addr [16]byte, virtual bool) *gvisorHost {
	h := &gvisorHost{ports: map[uint16]bool{}, ready: map[uint16][]*gvisorConn{}, addr: tcpip.AddrFrom16(addr)}
	o := stack.Options{NetworkProtocols: []stack.NetworkProtocolFactory{ipv6.NewProtocol}, TransportProtocols: []stack.TransportProtocolFactory{tcp.NewProtocol}}
	if virtual {
		h.clock = &clock{now: 1}
		o.Clock = h.clock
	}
	h.s = stack.New(o)
	set := func(x tcpip.SettableTransportProtocolOption) {
		must(h.s.SetTransportProtocolOption(tcp.ProtocolNumber, x))
	}
	cubic := tcpip.CongestionControlOption("cubic")
	recovery := tcpip.TCPRecovery(0)
	sack := tcpip.TCPSACKEnabled(true)
	wait := tcpip.TCPTimeWaitTimeoutOption(5 * time.Second)
	set(&cubic)
	set(&recovery)
	set(&sack)
	set(&wait)
	set(&tcpip.TCPReceiveBufferSizeRangeOption{Min: tcp.MinBufferSize, Default: tcp.DefaultSendBufferSize, Max: 8 << 20})
	set(&tcpip.TCPSendBufferSizeRangeOption{Min: tcp.MinBufferSize, Default: tcp.DefaultReceiveBufferSize, Max: 6 << 20})
	h.ep = channel.New(1<<16, 1280, "")
	must(h.s.CreateNIC(1, h.ep))
	must(h.s.AddProtocolAddress(1, tcpip.ProtocolAddress{Protocol: ipv6.ProtocolNumber, AddressWithPrefix: h.addr.WithPrefix()}, stack.AddressProperties{}))
	all, err := tcpip.NewSubnet(tcpip.AddrFromSlice(make([]byte, 16)), tcpip.MaskFromBytes(make([]byte, 16)))
	check(err)
	h.s.SetRouteTable([]tcpip.Route{{Destination: all, NIC: 1}})
	f := tcp.NewForwarder(h.s, tcp.DefaultSendBufferSize, 1024, h.accept)
	h.s.SetTransportProtocolHandler(tcp.ProtocolNumber, f.HandlePacket)
	return h
}

func (h *gvisorHost) accept(r *tcp.ForwarderRequest) {
	id := r.ID()
	h.mu.Lock()
	open := h.ports[id.LocalPort]
	h.mu.Unlock()
	if !open {
		r.Complete(true)
		return
	}
	c := &gvisorConn{h: h}
	ep, err := r.CreateEndpoint(&c.wq)
	if err != nil {
		r.Complete(true)
		return
	}
	r.Complete(false)
	ep.SocketOptions().SetKeepAlive(true)
	c.ep, c.port = ep, id.RemotePort
	h.mu.Lock()
	h.ready[id.LocalPort] = append(h.ready[id.LocalPort], c)
	h.mu.Unlock()
}

func (h *gvisorHost) to(now int64) {
	if h.clock != nil {
		h.clock.to(now)
	}
}

func (h *gvisorHost) Receive(now int64, pkts [][]byte) {
	h.to(now)
	for _, p := range pkts {
		pkt := stack.NewPacketBuffer(stack.PacketBufferOptions{Payload: buffer.MakeWithData(p)})
		h.ep.InjectInbound(header.IPv6ProtocolNumber, pkt)
		pkt.DecRef()
	}
	if h.clock != nil {
		settle()
	}
}

func (h *gvisorHost) Poll(now int64) (out [][]byte, next int64) {
	h.to(now)
	if h.clock != nil {
		settle()
	}
	for {
		p := h.ep.Read()
		if p == nil {
			break
		}
		v := p.ToView()
		out = append(out, bytes.Clone(v.AsSlice()))
		v.Release()
		p.DecRef()
	}
	if h.clock != nil {
		return out, h.clock.next()
	}
	return out, never
}

func (h *gvisorHost) Dial(now int64, to [16]byte, port uint16) Conn {
	h.to(now)
	c := &gvisorConn{h: h}
	ep, err := h.s.NewEndpoint(tcp.ProtocolNumber, ipv6.ProtocolNumber, &c.wq)
	must(err)
	c.ep = ep
	err = ep.Connect(tcpip.FullAddress{NIC: 1, Addr: tcpip.AddrFrom16(to), Port: port})
	if _, ok := err.(*tcpip.ErrConnectStarted); !ok {
		panic(fmt.Sprint("connect: ", err))
	}
	return c
}

func (h *gvisorHost) Listen(port uint16) { h.mu.Lock(); h.ports[port] = true; h.mu.Unlock() }

func (h *gvisorHost) Accept(now int64, port uint16) Conn {
	h.mu.Lock()
	defer h.mu.Unlock()
	q := h.ready[port]
	if len(q) == 0 {
		return nil
	}
	h.ready[port] = q[1:]
	return q[0]
}

func (h *gvisorHost) Close() {
	h.ep.Close()
	h.s.Close()
}

type gvisorConn struct {
	h    *gvisorHost
	ep   tcpip.Endpoint
	wq   waiter.Queue
	port uint16
	eof  bool
	err  tcpip.Error
}

func (c *gvisorConn) Write(b []byte) int {
	n, err := c.ep.Write(bytes.NewReader(b), tcpip.WriteOptions{})
	c.failed(err)
	return int(n)
}

func (c *gvisorConn) failed(err tcpip.Error) {
	switch err.(type) {
	case nil, *tcpip.ErrWouldBlock, *tcpip.ErrClosedForSend, *tcpip.ErrNotConnected:
	case *tcpip.ErrClosedForReceive:
		c.eof = true
	default:
		c.err = err
	}
}

func (c *gvisorConn) Read(n int) []byte {
	var w bytes.Buffer
	for w.Len() < n {
		_, err := c.ep.Read(&tcpip.LimitedWriter{W: &w, N: int64(n - w.Len())}, tcpip.ReadOptions{})
		if err != nil {
			c.failed(err)
			break
		}
	}
	return w.Bytes()
}

func (c *gvisorConn) CloseWrite() { c.ep.Shutdown(tcpip.ShutdownWrite) }
func (c *gvisorConn) Release()    { c.ep.Close() }

func (c *gvisorConn) State() State {
	switch c.err.(type) {
	case *tcpip.ErrConnectionReset, *tcpip.ErrConnectionAborted:
		return Reset
	case *tcpip.ErrConnectionRefused:
		return Refused
	case *tcpip.ErrTimeout:
		return TimedOut
	case nil:
	default:
		return Other
	}
	switch s := tcp.EndpointState(c.ep.State()); s {
	case tcp.StateConnecting, tcp.StateSynSent, tcp.StateSynRecv:
		return Connecting
	case tcp.StateTimeWait, tcp.StateClose:
		return Closed
	case tcp.StateError:
		c.failed(c.ep.LastError())
		if c.err == nil {
			return Other
		}
		return c.State()
	}
	if c.eof {
		return PeerFinished
	}
	return Open
}
