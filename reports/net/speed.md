# Speed of the networking ports against the originals

2026-12-26, one Linux x86-64 machine with 4 cores, upstream's Blood 0.0.23, release builds. Same inputs to both sides. **The machine was quiet** (load about 0.8, nothing else of ours running)
unless a row says otherwise. The number is Blood's time over the original's: under 1 the Blood is faster. Slower than the original means **not accepted yet** (decision 13). libllvm and clang are Blood's two release back ends.
One machine, few runs: differences of some percent are within what a second run changes.

| Stage | Operation | Original | libllvm | clang | |
|---|---|---|---|---|---|
| 1 Bonjour | read a packet | simple-dns (Rust), borrowing its input | 0.74 | 0.78 | |
| | read into owned records | simple-dns | 0.35 | 0.36 | |
| | read and write | simple-dns | 0.99 | 1.00 | even |
| 2 addresses | read | tailcat (Go) | 0.19 | 0.33 | |
| | read and write | tailcat | 0.18 | 0.20 | |
| 4 NaCl box, DERP | HSalsa20 alone | Go, `x/crypto` | 1.51 | 1.53 | **not accepted**; includes about 26 ns to cross from Go to C, of 140 |
| | shared key (X25519 and HSalsa20) | Go | 0.43 | 0.43 | what HSalsa20 is used for |
| | seal, open 0 bytes | Go | 1.22, 1.16 | 1.21, 1.17 | **not accepted**; the crossing is about half of it |
| | seal, open 46 bytes | Go | 1.00, 0.97 | 0.99, 0.98 | even |
| | seal, open 1280 bytes | Go | 0.67, 0.66 | 0.56, 0.55 | |
| | seal, open 64 KiB | Go | 0.52, 0.52 | 0.52, 0.52 | |
| | connect; and 200 packets | Tailscale's `derp` (Go) | 0.20; 0.25 | 0.21; 0.36 | |
| 4 TLS to the relay | connect and handshake, X25519MLKEM768 | Go's `crypto/tls`, the same | 0.70 | 0.70 | against Go with X25519 alone 1.08: `post-quantum.md` |
| 5 WireGuard | whole handshake, both sides | wireguard-go | 0.62 | 0.61 | |
| | seal, open 64 bytes | wireguard-go | 0.83, 0.77 | 0.84, 0.76 | |
| | seal 1280 bytes | wireguard-go (assembly) | 1.04 | 1.02 | **not accepted** |
| | open 1280 bytes | wireguard-go | 1.00 | 0.99 | even |
| | seal, open 1279 bytes | wireguard-go | 1.08, 0.92 | 1.06, 0.91 | seal **not accepted** |
| 6 TCP over IPv6 | 1 GiB one way, no network | gVisor, GOMAXPROCS 1 | 0.13 | 0.12 | Blood ~1.8 GB/s, gVisor ~0.23; gVisor's harness copies more: `tcp6.md` |
| 4 to 6 joined | 64 MiB each way through the same relay | tailcat to tailcat | | | below |

Where the seal of 1280 bytes goes: upstream's own ChaCha20-Poly1305 takes 757 ns (libllvm) and 740 (clang) of the 790 and 773; wireguard-go takes 757 for all of it. What is around the cipher is 33 ns.

**Joined**, 64 MiB each way at once, echoed, relayed by Tailscale's own DERP server (Go) in all rows, all on 127.0.0.1. Seconds, both ends and the relay sharing the 4 cores:

| Pairing (who dials) | seconds, 3 runs | vs tailcat↔tailcat |
|---|---|---|
| tailcat to tailcat (baseline) | 4.7, 5.9, 4.8 | 1.00 |
| tailcat dials Blood (Blood is the server) | 4.2, 3.1, 3.7 | 0.72 |
| Blood dials tailcat (Blood is the client) | 3.6, 3.1, 3.3 | 0.65 |
| Blood to Blood | 1.1, 1.0, 1.3 | 0.23 |

These are with SACK and CUBIC (libllvm; clang much the same). Faster than tailcat↔tailcat in every pairing. The relay (Go) is the same in all four, so what differs is the two ends; a single machine shares the cores between both ends and the relay, so these are rough.

3 iroh relay, 8 iroh's QUIC: not started, so no rows. An earlier version of the joined program stood still in about 1 of 8 of these runs; that is mended (`tailcat.md`).

## Rerun

| | |
|---|---|
| Bonjour, addresses, DERP, WireGuard, TCP | the `bench` part of each folder in `checks/net/` (its README) |
| Joined | `checks/net/tailcat/speed.sh TOOL PEER SCRATCH 67108864 1`, some times; about 15 s each |
