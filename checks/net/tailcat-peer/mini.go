package main

// The smallest stack that talks to tailcat, to show what is not needed: DERP
// over plain HTTP, the meow hello, WireGuard, and a hand-made IPv6 + TCP
// that sends one segment at a time. No disco, no STUN, no UDP socket.

import (
	"bytes"
	"context"
	crand "crypto/rand"
	"encoding/binary"
	"encoding/hex"
	"errors"
	"fmt"
	"net"
	"net/netip"
	"os"
	"time"

	"github.com/tailscale/tailcat"
	"github.com/tailscale/wireguard-go/conn"
	"github.com/tailscale/wireguard-go/device"
	"github.com/tailscale/wireguard-go/tun"
	"tailscale.com/derp"
	"tailscale.com/derp/derphttp"
	"tailscale.com/net/netmon"
	"tailscale.com/types/key"
	"tailscale.com/types/logger"
)

type mini struct {
	priv   key.NodePrivate
	peer   key.NodePublic
	dc     *derphttp.Client
	wgIn   chan []byte // from DERP to WireGuard
	ipIn   chan []byte // from the tunnel to us
	ipOut  chan []byte // from us to the tunnel
	meow   chan key.NodePublic
	dev    *device.Device
	closed chan struct{}
	skip   map[string]int // packets that are not ours to handle, ignored
}

func newMini(priv key.NodePrivate, derpPort int) *mini {
	m := &mini{priv: priv, wgIn: make(chan []byte, 256), ipIn: make(chan []byte, 256), ipOut: make(chan []byte, 256),
		meow: make(chan key.NodePublic, 8), closed: make(chan struct{}), skip: map[string]int{}}
	var err error
	m.dc, err = derphttp.NewClient(priv, fmt.Sprintf("http://127.0.0.1:%d/derp", derpPort), logger.Discard, netmon.NewStatic())
	check(err)
	check(m.dc.Connect(context.Background()))
	return m
}

func (m *mini) recv() {
	for {
		msg, err := m.dc.Recv()
		if err != nil {
			return
		}
		p, ok := msg.(derp.ReceivedPacket)
		if !ok {
			continue
		}
		b := bytes.Clone(p.Data)
		switch {
		case tailcat.IsMeowPacket(b):
			select {
			case m.meow <- p.Source:
			default:
			}
		case len(b) >= 4 && b[0] >= 1 && b[0] <= 4 && b[1]|b[2]|b[3] == 0:
			m.wgIn <- b
		default:
			m.skip[classify(b)]++
		}
	}
}

func (m *mini) up(peer key.NodePublic, psk [32]byte, allowed string) {
	m.peer = peer
	m.dev = device.NewDevice(miniTun{m}, miniBind{m}, &device.Logger{Verbosef: device.DiscardLogf, Errorf: device.DiscardLogf})
	raw, pub := m.priv.Raw32(), peer.Raw32()
	check(m.dev.IpcSet(fmt.Sprintf("private_key=%x\npublic_key=%x\npreshared_key=%x\nendpoint=derp\nallowed_ip=%s\n", raw, pub, psk, allowed)))
	check(m.dev.Up())
}

type miniEP struct{}

func (miniEP) ClearSrc()           {}
func (miniEP) SrcToString() string { return "" }
func (miniEP) DstToString() string { return "derp" }
func (miniEP) DstToBytes() []byte  { return []byte("derp") }
func (miniEP) DstIP() netip.Addr   { return netip.IPv4Unspecified() }
func (miniEP) SrcIP() netip.Addr   { return netip.IPv4Unspecified() }

type miniBind struct{ m *mini }

func (b miniBind) Open(uint16) ([]conn.ReceiveFunc, uint16, error) {
	return []conn.ReceiveFunc{func(slab []byte, ps []conn.ReceivedPacket) (int, error) {
		select {
		case p := <-b.m.wgIn:
			ps[0] = conn.ReceivedPacket{Size: copy(slab, p), Endpoint: miniEP{}}
			return 1, nil
		case <-b.m.closed:
			return 0, net.ErrClosed
		}
	}}, 1, nil
}
func (b miniBind) Close() error                                { return nil }
func (b miniBind) SetMark(uint32) error                        { return nil }
func (b miniBind) BatchSize() int                              { return 1 }
func (b miniBind) ParseEndpoint(string) (conn.Endpoint, error) { return miniEP{}, nil }
func (b miniBind) Send(bs [][]byte, _ conn.Endpoint, o int) error {
	for _, p := range bs {
		if err := b.m.dc.Send(b.m.peer, p[o:]); err != nil {
			return err
		}
	}
	return nil
}

type miniTun struct{ m *mini }

func (t miniTun) Read(slab []byte, ps []tun.ReadPacket) (int, error) {
	select {
	case p := <-t.m.ipOut:
		ps[0] = tun.ReadPacket{Offset: tun.ReadPacketSpacing, Size: copy(slab[tun.ReadPacketSpacing:], p)}
		return 1, nil
	case <-t.m.closed:
		return 0, os.ErrClosed
	}
}
func (t miniTun) Write(bs [][]byte, o int) (int, error) {
	for _, p := range bs {
		t.m.ipIn <- bytes.Clone(p[o:])
	}
	return len(bs), nil
}
func (t miniTun) File() *os.File           { return nil }
func (t miniTun) MTU() (int, error)        { return 1280, nil }
func (t miniTun) Name() (string, error)    { return "mini", nil }
func (t miniTun) Events() <-chan tun.Event { return make(chan tun.Event) }
func (t miniTun) Close() error             { return nil }
func (t miniTun) BatchSize() int           { return 1 }

// innerAddr is tailcat's inner address of a node key (tcAddrForKey).
func innerAddr(k key.NodePublic) netip.Addr {
	a := [16]byte{0xfd, 0x7a, 0x11, 0x5c, 0xa1, 0xe0}
	r := k.Raw32()
	copy(a[6:], r[:10])
	return netip.AddrFrom16(a)
}

const (
	fin, syn, rst, psh, ack = 1, 2, 4, 8, 16
)

type segment struct {
	srcPort, dstPort uint16
	seq, ack         uint32
	flags            byte
	win              uint16
	opts, data       []byte
	hop              byte
}

func (s segment) packet(src, dst netip.Addr) []byte {
	n := 20 + len(s.opts) + len(s.data)
	b := make([]byte, 40+n)
	b[0] = 0x60
	binary.BigEndian.PutUint16(b[4:], uint16(n))
	b[6], b[7] = 6, 64
	copy(b[8:], src.AsSlice())
	copy(b[24:], dst.AsSlice())
	t := b[40:]
	binary.BigEndian.PutUint16(t, s.srcPort)
	binary.BigEndian.PutUint16(t[2:], s.dstPort)
	binary.BigEndian.PutUint32(t[4:], s.seq)
	binary.BigEndian.PutUint32(t[8:], s.ack)
	t[12] = byte((20 + len(s.opts)) / 4 << 4)
	t[13] = s.flags
	binary.BigEndian.PutUint16(t[14:], s.win)
	copy(t[20:], s.opts)
	copy(t[20+len(s.opts):], s.data)
	binary.BigEndian.PutUint16(t[16:], tcpSum(b))
	return b
}

// tcpSum is the TCP checksum of an IPv6 packet whose checksum field is as in b
// (0 for a packet that is right).
func tcpSum(b []byte) uint16 {
	sum := uint32(6) + uint32(len(b)-40)
	for i := 8; i+1 < len(b); i += 2 {
		sum += uint32(b[i])<<8 | uint32(b[i+1])
	}
	if len(b)%2 == 1 {
		sum += uint32(b[len(b)-1]) << 8
	}
	for sum>>16 != 0 {
		sum = sum&0xffff + sum>>16
	}
	return ^uint16(sum)
}

func parseSegment(b []byte) (s segment, ok bool) {
	if len(b) < 60 || b[0]>>4 != 6 || b[6] != 6 || tcpSum(b) != 0 {
		return s, false
	}
	t := b[40:]
	h := int(t[12]>>4) * 4
	return segment{srcPort: binary.BigEndian.Uint16(t), dstPort: binary.BigEndian.Uint16(t[2:]), seq: binary.BigEndian.Uint32(t[4:]),
		ack: binary.BigEndian.Uint32(t[8:]), flags: t[13], win: binary.BigEndian.Uint16(t[14:]), opts: t[20:h], data: t[h:], hop: b[7]}, true
}

func (s segment) String() string {
	return fmt.Sprintf("flags=0x%02x win=%d hop=%d data=%d opts=%s", s.flags, s.win, s.hop, len(s.data), hex.EncodeToString(s.opts))
}

func miniClient(size, mss int) {
	r := startRelay(false)
	s := newServer(r.regionFor(true))
	ci, err := tailcat.ParseAddr(s.TailcatAddr())
	check(err)
	priv := key.NewNode()
	m := newMini(priv, portOf(r.tap.Addr()))
	go m.recv()
	srv := ci.ServerPublic.NodePublic
	hello := tailcat.EncodeMeowPing(priv.Public(), tailcat.DiscoPublicForNode(priv).DiscoPublic)
	for got := false; !got; {
		check(m.dc.Send(srv, hello))
		select {
		case from := <-m.meow:
			fmt.Println("mini: meowed; from the server's key:", from == srv)
			got = true
		case <-time.After(time.Second):
		}
	}
	me, to := innerAddr(priv.Public()), innerAddr(srv)
	fmt.Println("mini: inner address of the server is Server.Addr():", to == s.Addr())
	m.up(srv, ci.PresharedKey, to.String()+"/128")

	seg := segment{srcPort: 40001, dstPort: qrPort, seq: 1000, flags: syn, win: 65535}
	if mss > 0 {
		seg.opts = binary.BigEndian.AppendUint16([]byte{2, 4}, uint16(mss))
	} else {
		mss = 1220
	}
	t0 := time.Now()
	// ask sends seg until an answer that acknowledges all of it comes.
	other := 0
	ask := func(want uint32, each func(segment)) {
		for try := 0; try < 20; try++ {
			m.ipOut <- seg.packet(me, to)
			end := time.After(500 * time.Millisecond)
			for {
				select {
				case b := <-m.ipIn:
					a, ok := parseSegment(b)
					if !ok {
						other++
						continue
					}
					if a.flags&rst != 0 {
						check(errors.New("mini: reset by the server"))
					}
					each(a)
					if a.ack == want {
						return
					}
					continue
				case <-end:
				}
				break
			}
		}
		check(errors.New("mini: no answer"))
	}
	var next uint32
	ask(1001, func(a segment) {
		fmt.Println("mini: our SYN    ", seg)
		fmt.Println("mini: SYN-ACK got", a)
		next = a.seq + 1
	})
	out := make([]byte, size)
	crand.Read(out)
	var in []byte
	done := false
	take := func(a segment) {
		if a.seq == next {
			in = append(in, a.data...)
			next += uint32(len(a.data))
			if a.flags&fin != 0 {
				next++
				done = true
			}
		}
		if len(a.data) > 0 || a.flags&fin != 0 {
			m.ipOut <- segment{srcPort: 40001, dstPort: qrPort, seq: seg.seq + uint32(len(seg.data)), ack: next, flags: ack, win: 65535}.packet(me, to)
		}
	}
	seg.opts, seg.flags, seg.seq = nil, ack|psh, 1001
	for off := 0; off < size; {
		n := min(mss, size-off)
		seg.ack, seg.data = next, out[off:off+n]
		ask(seg.seq+uint32(n), take)
		off += n
		seg.seq += uint32(n)
	}
	seg.data, seg.flags, seg.ack = nil, ack|fin, next
	ask(seg.seq+1, take)
	seg.seq++
	for end := time.After(5 * time.Second); !done; {
		select {
		case b := <-m.ipIn:
			if a, ok := parseSegment(b); ok {
				take(a)
			}
		case <-end:
			check(errors.New("mini: no FIN"))
		}
	}
	fmt.Printf("mini: sent %d, got back %d, equal=%v, in %v; other inner packets ignored: %d; other relayed packets ignored: %v\n",
		len(out), len(in), bytes.Equal(in, out), time.Since(t0).Round(time.Millisecond), other, m.skip)
	time.Sleep(200 * time.Millisecond)
	r.report()
	netdev()
	if !bytes.Equal(in, out) {
		os.Exit(1)
	}
}

// miniServer answers the real client's meow and WireGuard, prints its SYN and
// resets the connection.
func miniServer() {
	r := startRelay(false)
	priv := key.NewNode()
	ci := tailcat.ConnInfo{ServerPublic: tailcat.NodePublic{NodePublic: priv.Public()}, ServerDiscoPublic: tailcat.DiscoPublicForNode(priv), PresharedKey: tailcat.NewPresharedKey()}
	ci.Region = append(ci.Region, r.regionFor(true))
	m := newMini(priv, portOf(r.tap.Addr()))
	go m.recv()
	c := tailcat.NewClient(ci.Addr())
	c.Logf = logf
	res := make(chan error, 1)
	go func() {
		ctx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
		defer cancel()
		_, err := c.DialTCPPort(ctx, qrPort)
		res <- err
	}()
	from := <-m.meow
	fmt.Println("mini: meow from the client's key:", from == c.PublicKey())
	m.up(from, ci.PresharedKey, innerAddr(from).String()+"/128")
	check(m.dc.Send(from, tailcat.EncodeMeowed()))
	for {
		select {
		case b := <-m.ipIn:
			s, ok := parseSegment(b)
			if !ok || s.flags&syn == 0 {
				fmt.Printf("mini: inner packet next-header=%d len=%d\n", b[6], len(b))
				continue
			}
			src, _ := netip.AddrFromSlice(b[8:24])
			dst, _ := netip.AddrFromSlice(b[24:40])
			fmt.Printf("mini: the real client's SYN: to port %d %v; addresses from the keys: %v %v\n", s.dstPort, s, src == innerAddr(from), dst == innerAddr(priv.Public()))
			m.ipOut <- segment{srcPort: s.dstPort, dstPort: s.srcPort, ack: s.seq + 1, flags: rst | ack}.packet(dst, src)
		case err := <-res:
			fmt.Println("client: dial ended with:", err)
			r.report()
			netdev()
			return
		}
	}
}
