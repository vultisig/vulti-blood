package wireguard

import (
	"bytes"
	crand "crypto/rand"
	"encoding/binary"
	"fmt"
	"math/rand/v2"
	"testing"
	"testing/synctest"
	"time"

	"github.com/tailscale/wireguard-go/device"
	"github.com/tailscale/wireguard-go/replay"
	"golang.org/x/crypto/blake2s"
)

func TestHashes(t *testing.T) {
	r, b := setup(t)
	n := *rounds
	for i := 0; i < n; i++ {
		key, input := randBytes(r, pick(r, 0, 1, 16, 32, 63, 64, 65, r.IntN(300))), randBytes(r, pick(r, 0, 1, 32, 63, 64, 65, 128, r.IntN(500)))
		want := device.VNKDF(key, input)
		h, _ := blake2s.New256(nil)
		h.Write(key)
		h.Write(input)
		want = h.Sum(want)
		if got := b.ask(blob(blob([]byte{5}, key), input)); !bytes.Equal(got, want) {
			t.Fatalf("round %d: KDFs of a %d-byte key and %d bytes differ", i, len(key), len(input))
		}
		key = randBytes(r, pick(r, 16, 32))
		m, _ := blake2s.New128(key)
		m.Write(input)
		if got := b.ask(blob(blob([]byte{6}, key), input)); !bytes.Equal(got, m.Sum(nil)) {
			t.Fatalf("round %d: MACs of %d bytes differ", i, len(input))
		}
	}
	say("hashes: %d rounds of KDF1, KDF2, KDF3, HMAC, hash and MAC", n)
}

func TestReplayWindow(t *testing.T) {
	r, b := setup(t)
	const limit = device.RejectAfterMessages
	total, taken := 0, 0
	for i := 0; i < *rounds/20; i++ {
		var f replay.Filter
		q := []byte{7}
		var want []byte
		at := uint64(0)
		if r.IntN(4) == 0 {
			at = limit - uint64(r.IntN(20000))
		}
		for range 400 {
			c := at
			switch r.IntN(8) {
			case 0:
				c = at + uint64(r.IntN(20000))
			case 1:
				c = at - uint64(r.IntN(20000))
			case 2:
				c = at - 8128 + uint64(r.IntN(5)) - 2
			case 3:
				c = at + uint64(r.IntN(130))*64
			case 4:
				c = at - uint64(r.IntN(200))
			case 5:
				c = limit + uint64(r.IntN(5)) - 3
				if r.IntN(20) > 0 {
					c = at + 1
				}
			default:
				c = at + uint64(r.IntN(3))
			}
			ok := f.ValidateCounter(c, limit)
			if ok && c > at {
				at = c
			}
			q = u64(q, c)
			if ok {
				want = append(want, 1)
				taken++
			} else {
				want = append(want, 0)
			}
			total++
		}
		if got := b.ask(q); !bytes.Equal(got, want) {
			t.Fatalf("sequence %d differs", i)
		}
	}
	say("replay window: %d counters, %d taken by both", total, taken)
}

// script gives the Go code its random bytes: 32 for an ephemeral key, 4 for an index.
type script struct{ b []byte }

func (s script) Read(p []byte) (int, error) {
	switch len(p) {
	case 32:
		return copy(p, s.b), nil
	case 4:
		return copy(p, s.b[32:36]), nil
	}
	return 0, fmt.Errorf("%d random bytes?", len(p))
}

func scripted(s []byte, f func()) {
	old := crand.Reader
	crand.Reader = script{s}
	defer func() { crand.Reader = old }()
	f()
}

func check(t *testing.T, what string, got, want []byte) {
	t.Helper()
	if !bytes.Equal(got, want) {
		at := 0
		for at < len(got) && at < len(want) && got[at] == want[at] {
			at++
		}
		t.Fatalf("%s differs: %d bytes against %d, first at %d", what, len(got), len(want), at)
	}
}

// ipLen is what receive.go makes of an inner packet: its length, or -1 for none.
func ipLen(p []byte) int {
	if len(p) == 0 {
		return -1
	}
	n := 0
	switch p[0] >> 4 {
	case 4:
		if len(p) < 20 {
			return -1
		}
		if n = int(binary.BigEndian.Uint16(p[2:])); n < 20 {
			return -1
		}
	case 6:
		if len(p) < 40 {
			return -1
		}
		n = int(binary.BigEndian.Uint16(p[4:])) + 40
	default:
		return -1
	}
	if n > len(p) {
		return -1
	}
	return n
}

// side is one identity twice: in the Go code and in the Blood.
type side struct {
	dev  *device.Device
	peer *device.Peer
	slot int
	pub  [32]byte
}

func twoSides(b *blood, r *rand.Rand) (x, y side) {
	k1, k2, psk := randKey(r), randKey(r), randKey(r)
	if r.IntN(8) == 0 {
		psk = [32]byte{}
	}
	p1, p2 := device.VNPublic(k1), device.VNPublic(k2)
	mk := func(k, pub, other [32]byte) side {
		d := device.NewDevice(newTun(), newBind(), quiet)
		must(d.SetPrivateKey(k))
		p, err := d.NewPeer(other)
		must(err)
		p.SetPresharedKey(psk)
		p.VNRun()
		return side{dev: d, peer: p, slot: b.tunnel(k, other, psk), pub: pub}
	}
	return mk(k1, p1, p2), mk(k2, p2, p1)
}

func (s side) close() {
	s.peer.VNStop()
	s.dev.Close()
}

// TestMessages: the same keys, ephemeral keys, indices and clock on both
// sides must give the same bytes, from either end; damaged ones must be
// refused by both or by neither.
func TestMessages(t *testing.T) {
	r, b := setup(t)
	synctest.Test(t, func(t *testing.T) {
		start := time.Now()
		ms := func() uint64 { return uint64(time.Since(start).Milliseconds()) }
		equal, bad, badBoth, packets, cookies := 0, 0, 0, 0, 0
		for equal < *rounds/10 {
			x, y := twoSides(b, r)
			for range 5 {
				// Longer than any limit on how often.
				time.Sleep(time.Duration(5000+r.IntN(300000))*time.Millisecond + time.Duration(r.IntN(1000000)))
				ip := goodPacket(r, 20+r.IntN(1261), uint64(packets))
				s1, s2 := randBytes(r, 40), randBytes(r, 40)
				var ask, answer []byte
				var err error
				scripted(s1, func() { ask, err = x.peer.VNInitiation() })
				must(err)
				first := b.drive(x.slot, opSend, ms(), time.Now().UnixNano(), s1, ip)
				if len(first.out) != 1 {
					t.Fatalf("%d messages where one was wanted", len(first.out))
				}
				check(t, "first message", first.out[0], ask)
				if r.IntN(3) == 0 {
					// A real cookie reply; then the next message has mac2.
					c := y.dev.VNCookieReply(ask)
					if r.IntN(4) == 0 {
						c[r.IntN(len(c))] ^= 1 << r.IntN(8)
					}
					b.drive(x.slot, opReceive, ms(), time.Now().UnixNano(), nil, c)
					x.peer.VNTakeCookie(c)
					time.Sleep(time.Duration(5400+r.IntN(130000)) * time.Millisecond)
					s1 = randBytes(r, 40)
					scripted(s1, func() { ask, err = x.peer.VNInitiation() })
					must(err)
					again := b.drive(x.slot, opPoll, ms(), time.Now().UnixNano(), s1, nil)
					check(t, "message with mac2", again.out[len(again.out)-1], ask)
					if !bytes.Equal(ask[132:], make([]byte, 16)) {
						cookies++
					}
				}
				for range 6 {
					d := damage(r, y.dev, ask, y.pub)
					if bytes.Equal(d, ask) {
						continue
					}
					ok := y.dev.VNAccept(d)
					rep := b.drive(y.slot, opReceive, ms(), time.Now().UnixNano(), randBytes(r, 40), d)
					if ok != (len(rep.out) == 1) {
						t.Fatalf("damaged first message: taken by Go %v, by the Blood %v", ok, len(rep.out) == 1)
					}
					bad++
					if !ok {
						badBoth++
					}
				}
				if !y.dev.VNAccept(ask) {
					t.Fatal("Go refuses its own message")
				}
				scripted(s2, func() { answer, err = y.peer.VNResponse() })
				must(err)
				rep := b.drive(y.slot, opReceive, ms(), time.Now().UnixNano(), s2, ask)
				if len(rep.out) != 1 {
					t.Fatal("the Blood does not answer")
				}
				check(t, "answer", rep.out[0], answer)
				for range 4 {
					d := damage(r, x.dev, answer, x.pub)
					if bytes.Equal(d, answer) {
						continue
					}
					ok := x.dev.VNAccept(d)
					rep := b.drive(x.slot, opReceive, ms(), time.Now().UnixNano(), nil, d)
					if ok || len(rep.out) > 0 {
						t.Fatalf("damaged answer: taken by Go %v, by the Blood %v", ok, len(rep.out) > 0)
					}
					bad++
					badBoth++
				}
				if !x.dev.VNAccept(answer) {
					t.Fatal("Go refuses its own answer")
				}
				rep = b.drive(x.slot, opReceive, ms(), time.Now().UnixNano(), nil, answer)
				kx, ky := x.peer.VNKeypair(), y.peer.VNKeypair()
				// What waited comes first, sealed by both.
				if len(rep.out) == 0 {
					t.Fatal("nothing after the answer")
				}
				waited := ip
				for i, d := range rep.out {
					if i < len(rep.out)-1 {
						t.Fatal("more than one packet waited")
					}
					check(t, "first packet", d, device.VNSeal(kx, nil, waited))
					in := b.drive(y.slot, opReceive, ms(), time.Now().UnixNano(), nil, d)
					if len(in.inner) != 1 {
						t.Fatal("the first packet does not arrive")
					}
					check(t, "first inner packet", in.inner[0], waited)
					if _, ok := device.VNOpen(ky, bytes.Clone(d)); !ok {
						t.Fatal("Go does not open it")
					}
				}
				// Packets both ways, and strange ones that only Go's code will seal.
				for range 12 {
					from, to, kf, kt := x, y, kx, ky
					if r.IntN(2) == 0 {
						from, to, kf, kt = y, x, ky, kx
					}
					ip := goodPacket(r, 20+r.IntN(1261), uint64(packets))
					packets++
					rep := b.drive(from.slot, opSend, ms(), time.Now().UnixNano(), nil, ip)
					if len(rep.out) != 1 {
						t.Fatal("no packet")
					}
					check(t, "packet", rep.out[0], device.VNSeal(kf, nil, ip))
					in := b.drive(to.slot, opReceive, ms(), time.Now().UnixNano(), nil, rep.out[0])
					if len(in.inner) != 1 {
						t.Fatal("a packet does not arrive")
					}
					check(t, "inner packet", in.inner[0], ip)
					if p, ok := device.VNOpen(kt, bytes.Clone(rep.out[0])); !ok || !bytes.Equal(p[:len(ip)], ip) {
						t.Fatal("Go does not open the Blood's packet")
					}
				}
				for range 12 {
					odd := randBytes(r, r.IntN(1281))
					if len(odd) > 6 && r.IntN(5) > 0 {
						odd[0] = byte(pick(r, 4, 6)<<4) | odd[0]&15
						binary.BigEndian.PutUint16(odd[pick(r, 2, 4):], uint16(len(odd)+r.IntN(60)-50))
					}
					d := device.VNSeal(ky, nil, odd)
					in := b.drive(x.slot, opReceive, ms(), time.Now().UnixNano(), nil, d)
					plain, ok := device.VNOpen(kx, bytes.Clone(d))
					if !ok {
						t.Fatal("Go does not open its own")
					}
					want := ipLen(plain)
					if (want >= 0) != (len(in.inner) == 1) {
						t.Fatalf("odd inner packet of %d bytes: %d wanted, %d came", len(odd), want, len(in.inner))
					}
					if want >= 0 {
						check(t, "odd inner packet", in.inner[0], plain[:want])
					}
					// Seen twice, or with a wrong bit.
					if r.IntN(2) == 0 {
						d = device.VNSeal(ky, nil, goodPacket(r, 60, 0))
						d[r.IntN(len(d))] ^= 1 << r.IntN(8)
					}
					if in = b.drive(x.slot, opReceive, ms(), time.Now().UnixNano(), nil, d); len(in.inner) != 0 {
						t.Fatal("a replayed or damaged packet came through")
					}
					bad++
					badBoth++
				}
				equal++
				// Nobody answers any more: the timers of each run out, and its keys go.
				for _, s := range []side{x, y} {
					due := uint64(0)
					for due != never {
						due = b.drive(s.slot, opPoll, ms(), time.Now().UnixNano(), nil, nil).next
						if due != never {
							time.Sleep(time.Duration(due-ms()) * time.Millisecond)
						}
					}
				}
			}
			x.close()
			y.close()
			b.wipeAll()
		}
		say("messages: %d handshakes byte for byte (%d with mac2 from a real cookie), %d packets; %d damaged or odd: same verdict, %d refused by both",
			equal, cookies, packets, bad, badBoth)
	})
}

// damage changes a handshake message; half the time its mac1 is made right again.
func damage(r *rand.Rand, d *device.Device, m []byte, to [32]byte) []byte {
	m = bytes.Clone(m)
	index := false
	switch r.IntN(6) {
	case 0:
		m = m[:r.IntN(len(m))]
		return m
	case 1:
		return append(m, randBytes(r, 1+r.IntN(1300))...)
	case 2: // an ephemeral key of small order
		at := 8
		if len(m) == 92 {
			at = 12
		}
		copy(m[at:at+32], make([]byte, 32))
		switch r.IntN(3) {
		case 0:
			m[at] = 1
		case 1:
			copy(m[at:], bytes.Repeat([]byte{0xff}, 32))
			m[at], m[at+31] = 0xec, 0x7f
		}
	default:
		// Not the top bit of the type: there the Blood is stricter (report).
		for range 1 + r.IntN(3) {
			i := r.IntN(len(m) - 32)
			if i == 3 {
				i = 40
			}
			m[i] ^= 1 << r.IntN(8)
			// Nothing but mac1 covers the sender's index: with that made right
			// both would take the message, and the round would end here.
			index = index || i >= 4 && i < 8
		}
	}
	if index {
		return m
	}
	if r.IntN(4) > 0 {
		d.VNSetMAC1(m, to)
	}
	return m
}
