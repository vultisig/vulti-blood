# Networking in Blood: what the app uses, what there is, and a plan

2026-12-26. An experiment: nothing here ships, no cryptographer has reviewed any of it, and upstream calls its own TLS and crypto "early pre-alpha and
unaudited". Vulti read at `3f6bfc16`; Blood is upstream's 0.0.23. **Ran** and **read** are told apart throughout.

Details: `bonjour.md`, `iroh-wire.md`, `tailcat-wire.md`, `upstream.md`.

## Answer

1. **All three can be spoken by Blood without changing a protocol**, if two limits are accepted at first: every connection to another network stays on a
   relay, and no hole punching.
2. **Bonjour is done as a first slice** and works with the desktop app's own library (ran).
3. **The question that decided iroh is settled** (ran): iroh 1.7.0 talks, both ways, to a peer with none of its own QUIC extensions. Without that,
   a compatible subset would have meant multipath QUIC.
4. **tailcat is not Rust and not small, but it is the better next step.** Every app that has iroh also has tailcat, and apps from before iroh have
   tailcat alone, so it reaches every device. It needs no QUIC and no C. iroh needs both a QUIC and a TLS that upstream does not have in Blood.
5. **Upstream's QUIC is C.** `pkg/quic` is 3,066 lines of C shim over ngtcp2 and OpenSSL, with 3,326 lines of Blood around it. Using it gives
   an iroh soon, but not one in Blood. That choice is the owner's (below).

## 1. What the app uses

| | Bonjour | tailcat | iroh |
|---|---|---|---|
| What it is | the system's, or JmDNS on desktop | Tailscale's Go library, v0.8.0 `b9491c13` | Rust, 1.7.0, in `crates/vulti-net` with its own lock file |
| Where | every app | every app, second choice after the local network | every app, on trial beside tailcat, on by default |
| Finds or carries | finds | carries | carries |
| Used for | `_vulti._tcp`; TXT `auto=1` for sync hosts | inner TCP ports 47823 (codes) and 47824 (sync) | ALPNs `vulti/qr/1`, `vulti/sync/1`; one two-way stream; first byte `0x56` |
| Address | instance name | `tc` + base64url of CBOR, about 250 characters, **secret** | `vn` + key in hex + `,` + relay URL, carried inside the `tc` address under `vn` |
| Relays | none | tailcat's DERP map; the app measures and picks | n0's four public relays |
| Not used | subtypes, other types | allowlists, SSH, files, hybrid handshake | tickets, discovery, pkarr, 0-RTT, datagrams, gossip, port mapping |

- **Above them** all is one format, the same on every path: a frame is a 4-byte length and JSON, at most 1 MiB; or byte `0x01`, a 3-byte length and a sealed
  message. Then the pinned Vulti session. Blood has this already: `blood/helpers/agent_net/wire.blood`, `blood/pairing`, `blood/sync`.
- **A user in Blood waits for this.** `blood/helpers/agent_net`, the remote agent, is whole but for three parts: mDNS (a file stands in), tailcat, iroh.

**What authenticates what**

| Layer | Key | Proves |
|---|---|---|
| Vulti session | the devices' identity keys, pinned from the roster | **the only thing the app trusts** |
| iroh | Ed25519, one per device; its public half is the endpoint id | the peer is the one dialed. A listener takes anyone |
| tailcat | X25519 node key and a 32-byte pre-shared key | the peer has the address. A listener takes anyone who has it |
| Relays | TLS certificate | the relay only |
| Bonjour | nothing | nothing |

So a fault in these layers costs availability and privacy (who talks to whom, from where), not vault contents, as long as the session above holds.

## 2. What must be spoken, and what upstream has

"Ran" is what `upstream.md` built and ran on 0.0.23.

| Layer | Defined by | Upstream 0.0.23 | Missing |
|---|---|---|---|
| mDNS, DNS-SD | RFC 6762, 6763 | nothing | **written** |
| UDP, TCP, polling, timers | | works (ran) | IPv6 multicast, interface names, `recvmsg`, options before `bind`; all can be done from our package |
| tailcat address | tailcat `wire.go`; RFC 8949 | `pkg/cbor`, base64url (ran) | the record itself |
| DERP relay | Tailscale's `derp.go` is the specification | TLS 1.3 client, HTTP upgrade (ran) | NaCl box (XSalsa20), frames |
| tailcat "meow" | tailcat `disco.go` | | 69 bytes out, 5 back |
| WireGuard | whitepaper | X25519, BLAKE2s, ChaCha20-Poly1305 (ran) | the protocol; HMAC and HKDF over BLAKE2s |
| TCP inside the tunnel | RFC 9293, 6298, 5681 | nothing | a small TCP over IPv6 |
| iroh relay | `iroh-relay` source; RFC 6455 | WebSocket client, BLAKE3, Ed25519 (ran) | handshake and frames |
| iroh TLS | RFC 8446, 7250, 9001 | TLS 1.3 in Blood, X.509 only (ran) | raw public keys, client certificates, QUIC mode, X25519MLKEM768 |
| iroh QUIC | RFC 9000, 9001, 9002 | **in C**; its tests ran 30 of 31, 78 of 79 for HTTP/3, the two others for want of IPv6 here | all of it, in Blood |
| iroh direct paths | noq's multipath draft and n0's own NAT frames | nothing | large; undocumented but for the source |
| tailcat direct paths | Tailscale's disco; RFC 5389 | nothing | medium |

**Upstream's QUIC, C against Blood.** The packets, loss recovery, streams, TLS and keys are ngtcp2 and OpenSSL. Blood has the variable-length integers, a header
reader, the sockets and the API. For iroh it lacks raw keys, client certificates, a check by key, and leaving out the server name. A probe on a copy
got raw Ed25519 keys both ways with 29 more lines of C (ran, against itself; **not against iroh**, and it checked no identity).

**A QUIC in Blood**: my estimate is 6,000 to 9,000 lines, and 1,000 to 1,500 more in TLS. noq-proto, which does more, is 46,700 lines of Rust without its test
files. Upstream has the pieces of the TLS key schedule public; ML-KEM-768 is in `blood/mlkem`.

## 3. Stages

Sizes are lines of Blood without tests, estimated except the first. Every stage is proven the same way: the real implementation at the other end on loopback, in a
network namespace that has nothing else; both directions; exact counts; both back ends; broken copies that must be caught; speed beside the Rust or Go.

| | Stage | Size | Proven against |
|---|---|---|---|
| **1** | **Bonjour**: done | 1,000 | JmDNS live; simple-dns for bytes |
| 2 | Addresses: `tc`, with the `vn` part put in and taken out | 300 | tailcat's own parser and encoder; vulti-net's rules |
| 3 | iroh relay client: WebSocket, challenge, frames | 500 | iroh-relay's client, through a relay written here; see the note |
| 4 | DERP client and NaCl box | 700 | Tailscale's own DERP server |
| 5 | WireGuard, both roles | 1,200 | wireguard-go inside the real tailcat |
| 6 | TCP over IPv6 in the tunnel, with loss | 1,200 to 2,000 | the real tailcat, 1 MiB each way, then with packets dropped |
| | **After 6: every shipped device can be reached, by relay** | | |
| 7 | The agent on it: mDNS and tailcat in place of its stand-ins | small; `blood/helpers` is frozen | the Kotlin agent's harness |
| 8 | iroh by QUIC | by the owner's choice | iroh itself; `checks/net/iroh` is ready |
| 9 | Direct paths for tailcat: disco, STUN | 800 | the real tailcat |
| 10 | Direct paths for iroh | several thousand | iroh |

- **Stage 3's test is weaker than the others.** n0's relay server needs ten crates that are not in the lock file, so the server side would be ours. Its real client can check our relay,
  and our relay then our client; n0's real server stays untried. The ten crates would be a new download.
- **Whole TLS to a real relay** (stages 3 and 4) can be tested here only with a certificate of our own.
- I would do 2, 4, 5, 6 first and 3 when stage 8 is decided, since a relay client alone carries nothing.

**What should stay as it is longest:** direct paths (stages 9, 10). They are the largest part, the least written down, change with each release, and can only be judged on real
networks, which these tests may not touch. Then iroh's QUIC. The apps should keep the Go and Rust libraries whatever comes of this.

## 4. Sizes to keep in mind

| Rust or Go, lines without test files | |
|---|---|
| iroh 29,100; iroh-relay 14,600; noq-proto 46,700; rustls 46,700 | what `vulti-net`'s 577 lines stand on |
| magicsock 11,700; wireguard-go's device 6,600; gVisor's TCP 16,600; DERP 1,300 | the parts of tailcat |

A Blood subset would be about a tenth of either, by the estimates above. What is left out is mostly what makes them good: direct paths, moving between networks, congestion control tuned over years.

## 5. For the owner

**To decide**

1. **iroh's QUIC (stage 8).** (a) Upstream's C with about 200 lines of C and 200 of Blood changed: soonest, but the hard part is ngtcp2 and OpenSSL, on neither Windows nor phones today.
   (b) QUIC in Blood: 7,000 to 10,500 lines of new, unreviewed protocol code with TLS in it. (c) Neither: tailcat alone, which reaches every device.
   I recommend (c) until stage 6 works, then (a) as a throwaway to learn from, and (b) only if Blood networking is wanted for its own sake.
2. **Relay only at first.** No protocol change, but slower, and the relay's operator sees when and how much two devices talk, even on the same network if Bonjour fails.
3. **X25519MLKEM768.** iroh would accept a Blood without it, and those connections would silently lose iroh's protection against a later quantum computer. I would not build an
   iroh without it; ML-KEM is in `blood/mlkem`.

**Would be a protocol change**, so not done: X.509 or no client certificate in iroh, other ALPNs, an IP address in the `vn` address, another TXT record, tailcat's hybrid handshake.

**Found in what ships** (nothing changed, nobody told)

1. **tailcat gives a device's network addresses to whoever knows its public key, without the pre-shared key** (ran). That is the relay's operator, and everyone who ever had the
   address. By reading, that includes addresses on the home network, which the relay does not see otherwise.
2. **A tailcat server never forgets a client** (ran: 50 that came and left stayed). The app uses a new key for every dial, so an app that stays up collects one for each dial it receives, and
   anyone who knows the public key can add more.
3. A tailcat address can switch off the check of the relay's certificate, and one without a key is accepted and dialed until time runs out. A scanned code could hold either.
4. iroh's relay handshake versions 1 and 2 let a dishonest relay replay a login to another relay (read; version 3 mends it).
5. Apple, Android and desktop check slightly different things to tell a sync host from a code host (`bonjour.md`). No effect today.

## 6. For the fork's gap list

- UDP: options before `bind`, multicast interface, TTL and loop, IPv6 multicast join, interface names and IPv6 addresses, `recvmsg` with packet info and ECN. `set_broadcast` is on dev.
- No DNS message codec.
- `pkg/tls`: raw public keys, client certificates, exporter, QUIC mode, X25519MLKEM768.
- `std.crypto`: XSalsa20-Poly1305, HMAC and HKDF over BLAKE2s, ML-KEM, a public AES block (for QUIC's header protection).
- `pkg/quic` is C, and cannot be pointed at a private prefix but by a wrapper around the compiler.
- No WireGuard or Noise, STUN, or TCP in user space.

## 7. Not known

- Anything on a real network: NAT, loss, real relays and their rules, Apple's and Android's mDNS.
- IPv6: this machine has none.
- The moved fork: not there yet. Everything ran on upstream's 0.0.23 alone.
- Which relay version n0's public relays speak.
- Constant time and residue: **not checked** for anything here. Bonjour handles no secret.

## 8. Downloads

| What | From | sha256 |
|---|---|---|
| Blood 0.0.23, linux-x86_64 | upstream's release | `22bc7b48...6ec9a`, as in the release notes |
| crates | crates.io, `--locked` to `crates/vulti-net/Cargo.lock` | by the lock file |
| tailcat v0.8.0 and 44 Go modules | GitHub at `b9491c13`; proxy.golang.org | by `go.sum` |
| jmdns 3.6.5 | Maven Central | `d20cff6e...08af`; SHA-1 as published |
| ngtcp2 1.25.0 | its GitHub release, `ngtcp2-1.25.0.tar.xz` | `2a34d2484ba17847a5d11965704e9dd0fac4c6d8efc75ffe1ec7de66d8c6b6fb`, as published beside it |
| OpenSSL 4.1.0 | its GitHub release, `openssl-4.1.0.tar.gz` | `50c17baf54cb008f6ce42d50deb4b28050a1aad711636cabd4b241c7e90cc2fd`, as published beside it |

The last two are built in `/opt/net/prefix`; the system's OpenSSL is untouched. Signatures were not checked, only the published checksums.
