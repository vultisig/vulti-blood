package main

/*
#cgo LDFLAGS: -lvt_tcp6 -lm -lpthread
#include <stddef.h>
#include <stdint.h>
int64_t vt_parse(const uint8_t *p, size_t n, const uint8_t *me, size_t men, uint8_t *out, size_t outn);
int64_t vt_build(const uint8_t *h, size_t hn, const uint8_t *o, size_t on, const uint8_t *a, size_t an, const uint8_t *b, size_t bn, uint8_t *out, size_t outn);
int32_t blood_last_trap_code(void);
*/
import "C"

import (
	"bytes"
	"encoding/binary"
	"fmt"
	"math/rand/v2"
	"unsafe"

	"gvisor.dev/gvisor/pkg/tcpip"
	"gvisor.dev/gvisor/pkg/tcpip/checksum"
	"gvisor.dev/gvisor/pkg/tcpip/header"
)

func ptr(b []byte) (*C.uint8_t, C.size_t) {
	if len(b) == 0 {
		return nil, 0
	}
	return (*C.uint8_t)(unsafe.Pointer(&b[0])), C.size_t(len(b))
}

func trapped() {
	if c := C.blood_last_trap_code(); c != 0 {
		panic(fmt.Sprint("the Blood trapped: ", c))
	}
}

func bloodBuild(head, opts, a, b []byte) []byte {
	out := make([]byte, 60+len(opts)+len(a)+len(b))
	p1, n1 := ptr(head)
	p2, n2 := ptr(opts)
	p3, n3 := ptr(a)
	p4, n4 := ptr(b)
	p5, n5 := ptr(out)
	n := C.vt_build(p1, n1, p2, n2, p3, n3, p4, n4, p5, n5)
	trapped()
	return out[:n]
}

func bloodParse(p, me []byte) []byte {
	out := make([]byte, 76)
	p1, n1 := ptr(p)
	p2, n2 := ptr(me)
	p3, n3 := ptr(out)
	ok := C.vt_parse(p1, n1, p2, n2, p3, n3)
	trapped()
	if ok == 0 {
		return nil
	}
	return out
}

// gvBuild writes the packet with gVisor's header types and checksums.
func gvBuild(head, opts, data []byte) []byte {
	src, dst := tcpip.AddrFromSlice(head[:16]), tcpip.AddrFromSlice(head[16:32])
	tl := header.TCPMinimumSize + len(opts)
	p := make([]byte, header.IPv6MinimumSize+tl+len(data))
	header.IPv6(p).Encode(&header.IPv6Fields{PayloadLength: uint16(tl + len(data)), TransportProtocol: header.TCPProtocolNumber, HopLimit: 64, SrcAddr: src, DstAddr: dst})
	t := header.TCP(p[header.IPv6MinimumSize:])
	be := binary.BigEndian
	t.Encode(&header.TCPFields{SrcPort: be.Uint16(head[32:]), DstPort: be.Uint16(head[34:]), SeqNum: be.Uint32(head[36:]), AckNum: be.Uint32(head[40:]),
		DataOffset: uint8(tl), Flags: header.TCPFlags(head[44]), WindowSize: be.Uint16(head[45:])})
	copy(t[20:], opts)
	copy(t[tl:], data)
	x := header.PseudoHeaderChecksum(header.TCPProtocolNumber, src, dst, uint16(tl+len(data)))
	x = checksum.Checksum(data, x)
	t.SetChecksum(^t.CalculateChecksum(x))
	return p
}

// gvParse is what gVisor's IPv6 and TCP make of a packet before a connection
// is looked for, in the form of vt_parse.
func gvParse(p, me []byte) []byte {
	ip := header.IPv6(p)
	if !ip.IsValid(len(p)) || ip.TransportProtocol() != header.TCPProtocolNumber || !bytes.Equal(p[24:40], me) {
		return nil
	}
	if header.IsV6MulticastAddress(ip.SourceAddress()) || ip.SourceAddress().Unspecified() || bytes.Equal(p[8:24], me) {
		return nil
	}
	seg := p[40 : 40+int(ip.PayloadLength())]
	if len(seg) < header.TCPMinimumSize {
		return nil
	}
	t := header.TCP(seg)
	off := int(t.DataOffset())
	if off < header.TCPMinimumSize || off > len(seg) {
		return nil
	}
	if _, valid, ok := header.TCPValid(t[:off], func() uint16 { return checksum.Checksum(seg[off:], 0) }, uint16(len(seg)-off), ip.SourceAddress(), ip.DestinationAddress(), false); !ok || !valid {
		return nil
	}
	be := binary.BigEndian
	out := append([]byte{}, p[8:24]...)
	out = append(out, seg[0:12]...)
	out = append(out, seg[13])
	out = append(out, seg[14:16]...)
	mss, ws := uint16(0xffff), byte(0xff)
	sack := make([]byte, 34)
	if t.Flags().Contains(header.TCPFlagSyn) {
		o := header.ParseSynOptions(seg[20:off], t.Flags().Contains(header.TCPFlagAck))
		if o.MSS != header.TCPDefaultMSS {
			mss = o.MSS
		}
		if o.WS >= 0 {
			ws = byte(o.WS)
		}
		if o.SACKPermitted {
			sack[0] = 1
		}
	} else {
		o := header.ParseTCPOptions(seg[20:off]).SACKBlocks
		sack[1] = byte(len(o))
		for i, b := range o {
			be.PutUint32(sack[2+8*i:], uint32(b.Start))
			be.PutUint32(sack[6+8*i:], uint32(b.End))
		}
	}
	out = append(be.AppendUint16(out, mss), ws)
	out = be.AppendUint32(out, uint32(40+off))
	return append(be.AppendUint32(out, uint32(40+len(seg))), sack...)
}

func packets(seed uint64, rounds int) bool {
	r := rand.New(rand.NewPCG(seed, 7))
	some := func(n int) []byte {
		b := make([]byte, n)
		for i := range b {
			b[i] = byte(r.Uint32())
		}
		if r.IntN(10) == 0 { // where the folding of a checksum matters
			for i := range b {
				b[i] = 0xff
			}
		}
		return b
	}
	built, read, refused, bad, skipped, sacks := 0, 0, 0, 0, 0, 0
	for range rounds {
		head := some(47)
		head[0], head[16] = 0xfd, 0xfd
		opts := some(4 * r.IntN(11))
		if r.IntN(2) == 0 {
			opts = [][]byte{{}, {2, 4, 4, 0xc4}, {2, 4, 4, 0xc4, 1, 3, 3, 8}, {2, 4, 4, 0xc4, 4, 2, 8, 10, 1, 2, 3, 4, 0, 0, 0, 0, 1, 3, 3, 8}, {1, 3, 3, 15}, {1, 1, 1, 0}, {0, 2, 4, 9}, {3, 3, 2, 2, 4, 9, 9, 0}, {4, 2, 1, 1},
				append([]byte{1, 1, 5, 10}, some(8)...), append([]byte{1, 1, 5, 34}, some(32)...), append([]byte{5, 18}, some(18)...), append([]byte{1, 1, 5, 12}, some(8)...),
				append([]byte{1, 1, 5, 26}, some(20)...)}[r.IntN(14)]
		}
		data := some([]int{0, 1, r.IntN(1221), 1220, r.IntN(20000)}[r.IntN(5)])
		cut := 0
		if len(data) > 0 {
			cut = r.IntN(len(data) + 1)
		}
		want := gvBuild(head, opts, data)
		got := bloodBuild(head, opts, data[:cut], data[cut:])
		built++
		if !bytes.Equal(got, want) {
			bad++
			if bad < 5 {
				fmt.Printf("built differently: head %x options %x data %d\n", head, opts, len(data))
			}
		}
		// Read: whole, longer, shorter, damaged.
		me := want[24:40]
		for k := range 6 {
			p := bytes.Clone(want)
			switch k {
			case 1:
				p = append(p, some(1+r.IntN(9))...)
			case 2:
				p = p[:r.IntN(len(p))]
			case 3:
				p[r.IntN(len(p))] ^= 1 << r.IntN(8)
			case 4:
				p[r.IntN(min(len(p), 80))] = byte(r.Uint32())
			case 5: // a wrong field under a right checksum
				q := bytes.Clone(head)
				q[r.IntN(16)] = byte(r.Uint32())
				p = gvBuild(q, opts, data)
				p[52] = byte(r.Uint32())
				p[4+r.IntN(2)] ^= byte(r.IntN(8))
				n := int(binary.BigEndian.Uint16(p[4:]))
				if 40+n <= len(p) && n >= 20 {
					p[56], p[57] = 0, 0
					s := header.PseudoHeaderChecksum(header.TCPProtocolNumber, tcpip.AddrFromSlice(p[8:24]), tcpip.AddrFromSlice(p[24:40]), uint16(n))
					binary.BigEndian.PutUint16(p[56:], ^checksum.Checksum(p[40:40+n], s))
				}
			}
			a, b := bloodParse(p, me), gvParse(p, me)
			if a == nil && b == nil {
				refused++
				continue
			}
			if b != nil && b[42]+b[43] > 0 {
				sacks++
			}
			// A timestamp of the wrong length ends gVisor's reading of the options, and the Blood does not look at those.
			if a != nil && b != nil && bytes.IndexByte(p[60:binary.BigEndian.Uint32(a[34:])], 8) >= 0 {
				a, b = a[:42], b[:42]
				skipped++
			}
			read++
			if !bytes.Equal(a, b) {
				bad++
				if bad < 5 {
					fmt.Printf("read differently (case %d):\n blood  %x\n gvisor %x\n header %x\n", k, a, b, p[:min(len(p), 100)])
				}
			}
		}
	}
	fmt.Printf("packets seed %d: %d built the same, %d read the same, %d refused by both, %d MISMATCHES; %d with SACK, %d compared without\n", seed, built, read, refused, bad, sacks, skipped)
	return bad == 0
}
