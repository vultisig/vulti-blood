// With Go's internal/routebsd beside it: what net.Interfaces and Interface.Addrs make of a table on Apple's systems (net/interface_bsd.go).
package rib

import (
	"encoding/binary"
	"errors"
	"net"
)

// What its binary.go and route.go have.
type binaryByteOrder = binary.ByteOrder

var (
	littleEndian       binaryByteOrder = binary.LittleEndian
	bigEndian          binaryByteOrder = binary.BigEndian
	errMessageMismatch                 = errors.New("message mismatch")
	errMessageTooShort                 = errors.New("message too short")
	errInvalidMessage                  = errors.New("invalid message")
	errInvalidAddr                     = errors.New("invalid address")
)

func Read(b []byte) ([]net.Interface, map[int][]net.Addr, error) {
	msgs, err := parseRIB(b)
	if err != nil {
		return nil, nil, err
	}
	var ifs []net.Interface
	addrs := map[int][]net.Addr{}
	for _, m := range msgs {
		switch m := m.(type) {
		case *InterfaceMessage:
			i := net.Interface{Index: m.Index, Name: m.Name}
			if m.Flags&1 != 0 {
				i.Flags |= net.FlagUp
			}
			if m.Flags&8 != 0 {
				i.Flags |= net.FlagLoopback
			}
			ifs = append(ifs, i)
		case *InterfaceAddrMessage:
			var mask net.IPMask
			if sa, ok := m.Addrs[d_RTAX_NETMASK].(*InetAddr); ok {
				mask = sa.IP.AsSlice()
			}
			if sa, ok := m.Addrs[d_RTAX_IFA].(*InetAddr); ok && mask != nil {
				addrs[m.Index] = append(addrs[m.Index], &net.IPNet{IP: sa.IP.AsSlice(), Mask: mask})
			}
		}
	}
	return ifs, addrs, nil
}
