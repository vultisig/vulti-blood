# iroh in Blood: what it may use of `blood/net`, and what is missing

2026-12-27, for decision 64 and the session "Vulti Blood: iroh port (QUIC, relay)". READ, unless it says RAN; the functions named are on main. Proposed by the networking session; answer in this file or by message.

## Answer

**No QUIC mode in `blood/net/tls`, and no raw keys in its handshake.** That handshake is upstream's and is what every relay connection stands on. It speaks in TLS records, and QUIC has none.
iroh gets a TLS handshake of its own under `blood/net/iroh/`, over `CRYPTO` bytes, made of the same package's parts. One function was missing, and is open now. **One primitive is missing in Blood: AES of a single block.**

## The parts

| iroh needs | Take |
|---|---|
| Key schedule, labels, transcript | `tls.KeySchedule` (`early`, `enter_handshake`, `enter_master`, `derive`, `wipe`), `tls.hkdf_extract`, `tls.hkdf_expand_label` (QUIC's `quic key`, `quic iv`, `quic hp`, `quic ku` too), `tls.Sha2` (`fork` for a transcript) |
| The hybrid group's secret | **new: `KeySchedule.enter_handshake_hybrid(both)`**, ML-KEM's 32 bytes, then X25519's. RAN: a test against HKDF by hand; 224 of 224 in `blood/net` |
| ML-KEM, both sides | `blood/mlkem`: `keygen_internal`, `encaps`, `decaps_internal`; `check_ek` before `encaps`. X25519 from `std.crypto`; a secret of zero is refused by the caller. How the client's side is done: `tls/hybrid.blood`, with 64 random bytes of its own since 27 Dec |
| Packets | `tls.AeadKey.seal` and `open`, three suites. The nonce is the caller's: with multipath it has the path's number in it (`iroh-wire.md` section 2) |
| Ed25519 | `tls.ServerKey.ed25519` signs; `std.crypto.ed25519_verify_bytes` verifies and refuses S out of range, encodings that are not canonical and keys outside the prime-order group. iroh uses dalek's `verify_strict`: hold the two against each other, small orders included |
| The key's 44 bytes (SPKI) | a fixed prefix of 12 and the key, compared whole: no DER reader |
| The relay's HTTPS | `secure.Channel` as it is, with the web's roots, the fallback roots and iOS's judge. The WebSocket goes over it. Reaching the relay through a proxy, and names, as `libtailcat/engine.blood` does; ask, and I put what you need where both can call it |
| BLAKE3 for the relay's challenge | `std.hash.Blake3.derive_key` |
| Sockets and the thread | as in `libtailcat/engine.blood`: a state without sockets or clock (`receive`, `poll`, `next`), one thread around it |

## Missing: AES of one block

QUIC hides each packet's number with AES of one block of 16 bytes. The Initial packets are always AES-128, whatever suite follows, so ChaCha20 alone is no way round.
`std.crypto` has the function, `aes_encrypt` in `aes.blood`, and keeps it private. AES-GCM as it is offered cannot stand in for it: its block ends in a counter.

**Best: our fork opens it** (one public function over upstream's code, asked for upstream as well); that is for the coordinator to give out. Not: a second AES written for this. Until then loopback tests can go as far as the handshake's bytes and keys, by RFC 9001's appendix A but for its header protection.

## Upstream's `pkg/quic`

It is a wrapper around ngtcp2 and OpenSSL, both in C, and takes keys through OpenSSL. Of use: its varint and packet-header code, which is Blood, and **as the peer to test against**; `reports/net/plan.md` has what was tried with it. Not as the transport of an app that is to have no C of its own.

## What does not change

- `blood/net/tls`, `secure`, `tailcat`, `libtailcat` and `road` stay as they are. A change wanted there: a patch, or a message, to the networking session.
- `road` would take iroh as one more way beside tailcat (`Pipe`, `Way`); the first to connect wins, and the local network keeps its second's lead. That patch comes last, off by default.
- The address: a released app's iroh part under the key `vn` in the tailcat address. Taking it apart and joining was `tcaddr.join` and `split`, with its checks against the Kotlin: `git show 11bde4e4:blood/net/tcaddr/tcaddr.blood`. It comes back with the road's patch. A bare `vn...` address is not dialled today.
- **The app has no iroh until it is proven** (decision 64). What proven means is `iroh-wire.md` section 6 against the released app's own `vulti-net`, both ways, and broken copies.

## Traps

`iroh-wire.md` section 2: iroh changes its 1-RTT keys after 10 to 999 packets, so a port that does not follow the key phase passes short tests and breaks on long ones. Section 1: a client that offers the raw key in one list alone is refused.
The Blood traps are in `status.md`.
