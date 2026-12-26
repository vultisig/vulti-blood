package main

import (
	"os"

	"golang.org/x/crypto/curve25519"
	"golang.org/x/crypto/nacl/box"
	"golang.org/x/crypto/salsa20/salsa"
	"tailscale.com/derp"
	"tailscale.com/types/key"

	"go4.org/mem"
)

// needles writes, for secrets/leak.c, made-up inputs and every secret made of
// them on the way, all with their bits turned over so that a search of the
// memory does not find the list itself. 32-byte records in this order: private
// key, the peer's public key, nonce (24 and 8 zeros), private key as clamped,
// X25519's secret, the box's key, XSalsa20's subkey; then 576 bytes of key
// stream (its first 32: Poly1305's key); then the length (2) and bytes of what
// a relay with that public key says.
func needles(file string, seed uint64) {
	r := newRng(seed)
	private, relay, nonce := r.bytes(32), r.bytes(32), append(r.bytes(24), make([]byte, 8)...)
	var public, raw, shared, sub [32]byte
	curve25519.ScalarBaseMult(&public, a32(relay))
	clamped := append([]byte{}, private...)
	clamped[0] &= 248
	clamped[31] = clamped[31]&127 | 64
	curve25519.ScalarMult(&raw, a32(private), &public)
	box.Precompute(&shared, &public, a32(private))
	salsa.HSalsa20(&sub, (*[16]byte)(nonce), &shared, &salsa.Sigma)
	ks := make([]byte, 576)
	var c [16]byte
	copy(c[:], nonce[16:24])
	salsa.XORKeyStream(ks, ks, &c, &sub)
	said := frame([]byte(heads[0]), 1, []byte(derp.Magic), public[:])
	said = frame(said, 3, key.NodePrivateFromRaw32(mem.B(relay)).SealTo(key.NodePrivateFromRaw32(mem.B(private)).Public(), []byte(infos[0])))
	said = frame(said, 5, r.bytes(200))
	var out []byte
	for _, b := range [][]byte{private, public[:], nonce, clamped, raw[:], shared[:], sub[:], ks, {byte(len(said) >> 8), byte(len(said))}, said} {
		out = append(out, b...)
	}
	for i := range out {
		out[i] = ^out[i]
	}
	check(os.WriteFile(file, out, 0o600))
}
