package main

import (
	"bytes"
	"encoding/binary"
	"encoding/hex"
	"fmt"
	"math/rand/v2"

	"golang.org/x/crypto/nacl/box"
	"golang.org/x/crypto/nacl/secretbox"
	"golang.org/x/crypto/salsa20/salsa"
)

type rng struct{ *rand.Rand }

func newRng(seed uint64) rng { return rng{rand.New(rand.NewPCG(seed, 0x76756c7469))} }

func (r rng) bytes(n int) []byte {
	b := make([]byte, n)
	i := 0
	for ; i+8 <= n; i += 8 {
		binary.LittleEndian.PutUint64(b[i:], r.Uint64())
	}
	for ; i < n; i++ {
		b[i] = byte(r.Uint32())
	}
	return b
}

func a32(b []byte) *[32]byte { return (*[32]byte)(b) }
func a24(b []byte) *[24]byte { return (*[24]byte)(b) }

// Points of low order and encodings above the prime (RFC 7748, section 5 has
// them reduced), with and without the top bit, which is to be ignored.
var oddPoints = func() (all [][]byte) {
	for _, s := range []string{
		"0000000000000000000000000000000000000000000000000000000000000000",
		"0100000000000000000000000000000000000000000000000000000000000000",
		"e0eb7a7c3b41b8ae1656e3faf19fc46ada098deb9c32b1fd866205165f49b800",
		"5f9c95bca3508c24b1d0b1559c83ef5b04445cc4581c8e86d8224eddd09f1157",
		"ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
		"edffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
		"eeffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
		"efffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
		"f6ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
		"ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
	} {
		b, err := hex.DecodeString(s)
		check(err)
		c := bytes.Clone(b)
		c[31] |= 0x80
		all = append(all, b, c)
	}
	return
}()

func (r rng) length() int {
	switch r.IntN(20) {
	case 0:
		return r.IntN(70000)
	case 1, 2, 3:
		return r.IntN(4096)
	case 4, 5, 6, 7:
		// Around the ends of blocks and of eight of them, less the MAC's 32 bytes.
		return max(0, 64*r.IntN(26)-32+r.IntN(5)-2)
	}
	return r.IntN(200)
}

func boxes(seed uint64, rounds int) {
	r := newRng(seed)
	zero := make([]byte, 32)
	var shared, zeroKeys, low, sealed, refused, damaged, blocks int
	for i := range rounds {
		private := r.bytes(32)
		public := new([32]byte)
		if i%4 == 0 {
			*public = *a32(oddPoints[r.IntN(len(oddPoints))])
		} else {
			*public = *a32(r.bytes(32))
		}
		if i%500 == 1 {
			private = make([]byte, 32)
		}
		var want [32]byte
		got := r.bytes(32)
		box.Precompute(&want, public, a32(private))
		ok := bShared(private, public[:], got)
		if bytes.Equal(private, zero) || bytes.Equal(public[:], zero) {
			// Tailscale's keys panic, golang.org/x/crypto goes on, Blood says no.
			zeroKeys++
			if ok {
				wrong("round %d: a zero key taken", i)
			}
		} else {
			shared++
			if !ok || !bytes.Equal(got, want[:]) {
				wrong("round %d: shared", i)
			}
			var none, h [32]byte
			salsa.HSalsa20(&h, new([16]byte), &none, &salsa.Sigma)
			if h == want {
				low++
			}
		}

		key, nonce, plain := r.bytes(32), r.bytes(24), r.bytes(r.length())
		var h [32]byte
		salsa.HSalsa20(&h, (*[16]byte)(nonce), a32(key), &salsa.Sigma)
		out := make([]byte, 32)
		bHSalsa20(key, nonce[:16], out)
		if !bytes.Equal(out, h[:]) {
			wrong("round %d: hsalsa20", i)
		}

		// The block number, 64 bits, near where its low half runs over too.
		at := r.Uint64()
		if i%2 == 0 {
			at = uint64(r.Uint32())<<32 - uint64(r.IntN(12))
		}
		ks := make([]byte, 1+r.IntN(512))
		if len(ks) > 128 {
			ks = ks[:max(129, len(ks))]
		}
		wantKs := make([]byte, len(ks))
		var c [16]byte
		copy(c[:], nonce[:8])
		binary.LittleEndian.PutUint64(c[8:], at)
		salsa.XORKeyStream(wantKs, wantKs, &c, a32(key))
		bSalsa20(key, nonce[:8], at, ks)
		blocks++
		if !bytes.Equal(ks, wantKs) {
			wrong("round %d: key stream, %d bytes from block %d", i, len(ks), at)
		}

		wantBox := secretbox.Seal(nil, plain, a24(nonce), a32(key))
		b := make([]byte, len(plain)+16)
		bSeal(key, nonce, plain, b)
		sealed++
		if !bytes.Equal(b, wantBox) {
			wrong("round %d: seal of %d bytes", i, len(plain))
		}
		back := make([]byte, len(plain))
		if !bOpen(key, nonce, wantBox, back) || !bytes.Equal(back, plain) {
			wrong("round %d: open of %d bytes", i, len(plain))
		}
		// Damage: one bit, a cut, more bytes, another nonce or key.
		for range 3 {
			d, k2, n2 := bytes.Clone(wantBox), bytes.Clone(key), bytes.Clone(nonce)
			switch r.IntN(6) {
			case 0:
				d = d[:r.IntN(len(d))]
			case 1:
				d = append(d, r.bytes(1+r.IntN(40))...)
			case 2:
				n2[r.IntN(24)] ^= 1 << r.IntN(8)
			case 3:
				k2[r.IntN(32)] ^= 1 << r.IntN(8)
			default:
				d[r.IntN(len(d))] ^= 1 << r.IntN(8)
			}
			_, wantOK := secretbox.Open(nil, d, a24(n2), a32(k2))
			room := bytes.Repeat([]byte{0x5a}, max(0, len(d)-16))
			ok := bOpen(k2, n2, d, room)
			damaged++
			if ok != wantOK {
				wrong("round %d: damaged box of %d bytes: Go %v, Blood %v", i, len(d), wantOK, ok)
			}
			if !ok {
				refused++
				if len(room) > 0 && bytes.Count(room, []byte{0x5a}) != len(room) {
					wrong("round %d: a refused box left something in the room", i)
				}
			}
		}
	}
	fmt.Printf("box seed %d: shared keys %d (%d of them from the all-zero secret), zero keys refused %d, key streams %d, sealed and opened %d, damaged %d, refused by both %d; %d mismatches\n",
		seed, shared, low, zeroKeys, blocks, sealed, damaged, refused, bad)
}
