# Networking in Blood: a parity plan

**iroh is out since 2026-12-27 (decision 58, `without-iroh.md`). What this file says of it is history.**

2026-12-26. An experiment: nothing here ships, no cryptographer has reviewed any of it, and upstream calls its own TLS and crypto "early pre-alpha and
unaudited". Vulti read at `3f6bfc16`; Blood is upstream's 0.0.23; tailcat v0.8.0 at `b9491c13`; iroh 1.7.0 in `crates/vulti-net`. **Ran** and **read** are told apart throughout.

**Decision 25 (owner, 2026-12-26)** changed the goal from a subset to **feature parity with tailcat and iroh as the app uses them**: TLS to the relay,
selective acknowledgement and congestion control, direct paths, moving between networks, iroh's relay and QUIC. Ported from the originals' logic, each
stage proven against the real peer before the next, no wire-protocol change, the speed bar of decision 13 per stage. Test peers may now use Tailscale's
and iroh's **public** relays and the relay map the app downloads — test keys only, no real vault/account/tailnet, no load tests or malformed traffic against
a public server (those stay on loopback against our own copy). Nothing ships; the apps keep the Go and Rust libraries.

Stages 1–6 of the old subset plan are done and work against the real peers on loopback (`tailcat.md`, and the per-part reports). This document is now the
**parity** plan: what is still missing to match the originals, in the owner's order.

**Owner, 2026-12-26: skip iroh for now; focus on tailcat parity (relay and direct).** iroh's part — its relay and especially QUIC (a 6,000–10,500-line
protocol-and-TLS stack in Blood, raw public keys and the post-quantum group, the least-reviewed piece) — is **parked**; the app keeps Rust iroh. tailcat
reaches every shipped device (every app has it; apps from before iroh have only it), so tailcat parity is what removes the feature regression everywhere.
The work is now **relay parity** (TLS to the relay, relay-map choice, rejoin; SACK and CUBIC) and **direct parity** (disco/STUN/UDP direct paths, moving
between networks). The iroh table below is kept as the record of what parking it leaves undone.

## What the app uses (unchanged)

| | Bonjour | tailcat | iroh |
|---|---|---|---|
| What | the system's, or JmDNS on desktop | Tailscale's Go library | Rust, in `crates/vulti-net` |
| Role | finds on the local network | carries, second choice | carries, on by default beside tailcat |
| Inner | — | TCP ports 47823 (codes), 47824 (sync) | ALPNs `vulti/qr/1`, `vulti/sync/1`; one two-way stream |
| Address | instance name | `tc` + base64url CBOR, **secret** | `vn` + key + relay URL, carried inside the `tc` address |
| Relays | none | tailcat's DERP map; the app measures and picks | n0's public relays |

**What authenticates what** (unchanged): only the pinned Vulti session is trusted end to end. iroh proves the dialed key; tailcat proves the address holder;
the relay's TLS proves the relay alone; Bonjour proves nothing. A fault below the session costs availability and metadata privacy, not vault contents.

## Parity: every feature the app's use depends on

**2026-12-27: `parity-2.md` is the table to go by**, run again against Go with what this one did not ask about. WebSocket, MISSING below, is not used by the app's Go.

HAVE = in `blood/net`, proven against the real peer (reports named). MISSING = to build for parity. Sizes are lines of Blood without tests, estimates but
where marked. "Proof" is always: the real implementation at the other end (loopback namespace, or a public relay where decision 25 allows), both
directions, exact counts, both back ends, broken copies that must be caught, and a speed row.

### tailcat

| Feature (app's use) | State | Size | Proof against the real peer |
|---|---|---|---|
| mDNS / Bonjour discovery | **HAVE** (`bonjour.md`) | 1,000 | JmDNS live; simple-dns for bytes |
| `tc` address, `vn` embedded, parse/encode | **HAVE** (`addresses.md`) | 300 | tailcat's parser/encoder; vulti-net's rules |
| DERP framing + NaCl box (XSalsa20-Poly1305) | **HAVE** (`derp.md`) | 700 | Tailscale's DERP server, plain HTTP |
| "meow" hello | **HAVE** (`tailcat.md`) | — | the real tailcat |
| WireGuard tunnel (IKpsk2), both roles, key renewal | **HAVE** (`wireguard.md`) | 1,200 | wireguard-go inside the real tailcat |
| Inner TCP over IPv6, loss recovery (NewReno) | **HAVE** (`tcp6.md`) | 1,700 | the real gVisor as tailcat runs it |
| Give up a silent/unreachable relay | **HAVE** (`tailcat.md`) | — | made relay in-test |
| **TLS to the relay** (X.509, SNI, cert check) | **HAVE** on loopback (`tls.md`); X25519MLKEM768 too (`post-quantum.md`) | 170 on upstream's `tls` | the real tailcat and DERP server over TLS, and once through a **public** relay |
| **Relay map: measure + choose a region** | **HAVE** on loopback (`relaymap.md`); fetching it is the caller's | 200 | the map the app downloads; Tailscale's relay behind two delays |
| **Rejoin: relay gone** | **HAVE** (`tailcat.md`); another relay of the region is the caller's to name | 100 | the real tailcat and DERP server, connections cut each 700 ms |
| **WebSocket upgrade** (where plain upgrade fails) | **MISSING** | 150 | a relay that only offers WebSocket |
| **SACK** (receiver blocks + sender RACK/SACK recovery) | **HAVE** (`tcp6.md`), RACK off as in tailcat | 900 | gVisor with SACK; reordering and loss |
| **CUBIC** (the congestion control gVisor runs) | **HAVE** (`tcp6.md`) | 300 | gVisor on the same bad networks, goodput beside it |
| **Direct paths**: disco, STUN, UDP, path choice | **HAVE** for IPv4 (`direct.md`) | 1,500–2,500 | the real tailcat; two networks (owner's Mac) |
| **Moving between networks**: re-STUN, endpoint change | **HAVE** (`direct.md`) | 400 | the real tailcat as the network changes |
| disco ping (`tc_client_disco_ping`) | **HAVE** | — | the real tailcat |

### iroh

| Feature (app's use) | State | Size | Proof against the real peer |
|---|---|---|---|
| `vn` address embed/extract | **HAVE** (`addresses.md`) | — | vulti-net's rules |
| Wire behaviour known (ran once: iroh talks to a plain QUIC v1 peer) | read/ran (`iroh-wire.md`) | — | iroh 1.7.0 itself |
| **iroh relay client**: WebSocket, challenge, frames (BLAKE3, Ed25519) | **MISSING** | 500 | iroh-relay's client; then a **public** n0 relay |
| **QUIC v1**: packets, loss, streams, one two-way stream | **MISSING** | 6,000–9,000 in Blood, or ~400 on upstream's C `pkg/quic` first | iroh itself (`checks/net/iroh` is ready) |
| **TLS for QUIC**: raw public keys (RFC 7250), QUIC mode, Ed25519 identity | **MISSING** | 1,000–1,500 (pkg/tls needs raw keys + QUIC mode) | iroh's handshake |
| **X25519MLKEM768** (iroh's post-quantum group) | **HAVE** in `blood/net/tls` (`post-quantum.md`) | done | Go's TLS and a public relay |
| ALPN `vulti/qr/1`, `vulti/sync/1` | **MISSING** (with QUIC) | — | iroh |
| **Direct paths / hole punching** | **MISSING** | several thousand | iroh; two networks (owner's Mac) |

## The plan, in the owner's order (decision 25)

One stage per commit, a speed row per stage (decision 13). Each stage built and proven on loopback first; the public-relay and two-network confirmations
are called out where they need hosts or the Mac. Heavy stages go to subagents; `status.md` stays current; hand over near the context limit.

**Stage 1 — TLS to the relay, relay choice, rejoin → a first public-relay run.** Wire upstream `pkg/tls` (X.509 client, SNI) under the DERP client in
place of the plain socket; fetch and parse the relay map the app downloads; measure the regions as the app does and choose one; handle a relay that drops,
is `Gone`, or is `Restarting` by joining again. Prove on loopback against our own TLS relay (our cert), then **once** against a public Tailscale relay
(test keys, one small transfer, polite). ~700 lines. Speed: TLS handshake and a relayed transfer beside the Go.

**Stage 2 — SACK and congestion control, ported from gVisor.** Port gVisor's receiver SACK blocks and the sender's SACK/RACK loss recovery and CUBIC, as
tailcat runs them — not redesigned. Prove against the real gVisor on the reordering and loss networks already in `checks/net/tcp6`, with goodput beside
gVisor's. ~1,200 lines. This closes the "up to 5× slower where SACK helps" gap in `tcp6.md`.

**Stage 3 — direct paths and moving between networks, ported from magicsock/disco.** disco messages, STUN, UDP path discovery, path choice, and the
re-STUN / endpoint-change path for a network change. Loopback and network namespaces first (a single host can show disco and path upgrade on two
namespaces). A true two-network run needs **the owner's Mac and a cloud session on another network** — listed below. ~2,000–3,000 lines.

**iroh (relay, then QUIC) — PARKED (owner, 2026-12-26).** Not worked now. When it resumes: the iroh relay client first (WebSocket/challenge/frames,
proven against iroh-relay's client then a public n0 relay), then QUIC begun on upstream's C `pkg/quic` wrapper (raw Ed25519 keys, X25519MLKEM768, the two
ALPNs) and ported to Blood after. The app keeps Rust iroh meanwhile; nothing regresses, because every device also has tailcat.

**Still owed (decision 16):** a minimal standalone reproducer of the `std.crypto.x25519` shared-secret stack residue on upstream's dev branch, and a report
draft for the owner to review and send privately. Leaves out any key-recovery demonstration; cites the literature. Not posted by this session.

## Hosts for the public-relay run

`tailcat.dev` and `controlplane.tailscale.com` are allowed since 2026-12-26 (owner). Each map was fetched once (RAN). The app uses tailcat's own map alone, which names four relays, none of
them under `tailscale.com`:

| Region | Relay |
|---|---|
| 301 New York | `tc301a.ipn.dev` |
| 302 San Francisco | `tc302a.ipn.dev` |
| 303 Frankfurt | `tc303a.ipn.dev` |
| 304 Tokyo | `tc304a.ipn.dev` |

`tc301a.ipn.dev` and `tc303a.ipn.dev` are allowed since 2026-12-26 (owner), and **the public run is done** (`tls.md`): this environment's proxy passes DERP's upgrade and the relay's own certificate.
Tailscale's general map is not used by the app. UDP (STUN, direct paths) cannot be expected to leave here at all.

## What a two-network run needs (stage 3, for the owner)

Direct paths cannot be shown between two namespaces on one host beyond the disco/path-upgrade logic. A real NAT-traversal run needs:
- the **owner's Mac** on one network (home NAT), attached to a session, running the real tailcat/iroh peer and our Blood peer;
- a **cloud session** on a different network;
- both reachable to the same public relay (the hosts above) for bootstrap only.
Until then, stage 3 is proven as far as loopback and namespaces allow, and the rest is marked **read**, not **ran**.

## Found in what ships (nothing changed, nobody told; see the per-part reports and `relay-key-crash.md`)

1. tailcat gives a device's network addresses to whoever knows its public key, without the pre-shared key (ran).
2. A tailcat server never forgets a client (ran).
3. A `tc` address can switch off the relay's certificate check, and one with an all-zero or low-order relay key crashes the app's linked libtailcat — a remote DoS, qualified in `relay-key-crash.md` (upstream already fixed it; the app's pin and tailcat `main` are not yet).
4. iroh's relay handshake versions 1 and 2 let a dishonest relay replay a login to another relay (read; version 3 mends it).
5. The three platforms check slightly different things to tell a sync host from a code host (`bonjour.md`); no effect today.

## Downloads

| What | From | sha256 |
|---|---|---|
| Blood 0.0.23, linux-x86_64 | upstream's release | `22bc7b48…6ec9a`, as in the release notes |
| crates | crates.io, `--locked` to `crates/vulti-net/Cargo.lock` | by the lock file |
| tailcat v0.8.0 and its Go modules | GitHub at `b9491c13`; proxy.golang.org | by `go.sum` |
| jmdns 3.6.5 | Maven Central | `d20cff6e…08af`; SHA-1 as published |
| ngtcp2 1.25.0, OpenSSL 4.1.0 | their GitHub releases | as published beside them; built in `/opt/net/prefix` |

Public-relay use (decision 25) and any new crates for an iroh-relay/QUIC test (named when stage 4 starts) are the only additions foreseen; each is named
to the coordinator before it is fetched.

## Not known / not checked

- Anything on a real network: NAT, real relays' rules, Apple's and Android's mDNS. IPv6: this machine has none.
- The moved fork (`vultisig/blood`, `vulti/all-0.0.23`): not built here; everything ran on upstream 0.0.23.
- Which relay version n0's public relays speak.
- Constant time and residue: not checked for anything here unless a report says so.
