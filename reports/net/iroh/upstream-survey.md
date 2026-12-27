# What exists in Blood for an iroh: take, adapt, leave

2026-12-27, for decision 64. **Unaudited; nothing ships; no protocol code is written yet.** READ = read in source. RAN = run here. METADATA = seen only in GitHub's search results.

## State of this survey: not complete

- anomalyco/blood is READ: v0.0.25, `dev` at eec87c7c, 469 branches by name, issues and pull requests by title, four pull requests' code.
- **Four outside repositories that matter most are METADATA only.** Read access was refused to this session on 27 December, and they were not fetched another way. Their rows have no verdict.
- None of the Blood code below was run here. A run of the tests on upstream's unmerged branch was refused as well. Upstream's own claims are marked as such.
- GitHub's search does not know Blood as a language. Found by topic (1,043 repositories, one word list over them), by name and by code search. A project with neither topic nor telling words is missed.

## Answer so far

1. **Upstream has no QUIC in Blood**, neither released nor on `dev`. `pkg/quic` is a C layer over ngtcp2 and OpenSSL. No issue asks for one in Blood.
2. **Upstream has written TLS for QUIC in Blood and not merged it**: `pkg/tls/quic.blood`, 900 lines, on the branch `bn/pr10-tls`. It is the best find that could be read: both roles, client certificates, secrets per level.
3. **Raw public keys (RFC 7250) exist nowhere upstream**, and no issue or pull request asks for them by name.
4. **Others have written QUIC in Blood**, and one repository calls itself "iroh written in blood". **Read these before 6,000 to 9,000 lines are begun**: they decide the largest item of the plan.

## Upstream, READ

Licence MIT throughout. "Early pre-alpha and unaudited", in its own words.

| Find | State | Lines, tests | Constant time | Verdict |
|---|---|---|---|---|
| `pkg/tls` | released | 14,526; 530 tests | upstream checks parts by BINSEC and ctgrind; its README lists the gaps | **have it**: `blood/net/tls` is v0.0.23 with our patch |
| `pkg/tls/quic.blood`, `QuicTlsSession` (PR 3141, closed; one commit, 8dfda551c, on `bn/pr10-tls`) | not merged; the QUIC part is not in the titles of the pieces it was split into | 900; 13 tests beside it, 632 lines, client certificates included | no claim found | **adapt**, see below |
| TLS 1.3 client certificates (PR 4854, open) | not merged | about 2,000 added; 22 tests, 945 lines | no claim found | **adapt**: the later form of the same author's work. Take its server states, not its X.509 |
| X25519MLKEM768 in `pkg/tls` (PR 2494, open) | not merged | 579 for ML-KEM; about 1,400 added in all | written without secret branches, it says; no tool run named | **adapt the server's half**; `blood/net/tls` has the client's only. Keep our `blood/mlkem` |
| ML-KEM-768 in `std.crypto` (PR 2605, open) | not merged | 861; 261 of tests | "in none of BINSEC/Rel, ctgrind", its README | **leave**: ours is compared with libcrux and in use. Go to upstream's once merged and checked |
| `pkg/quic` | released | 3,348 Blood, 3,086 C; 35 tests | OpenSSL's | **leave**, see "The C way". `varint.blood` (78 lines) and the header parser of `packet.blood` (122) are pure: **take** |
| `pkg/http/h3` | released | 7,262; 79 tests | | **leave**: iroh has no HTTP/3 |
| WebSocket: `pkg/http/websocket.blood`, `client/ws_client.blood` | released | 221; 1,917 | | **take the frames and the upgrade**. Offers one subprotocol only (issue 4271): enough for `iroh-relay-v2` alone, not for iroh's list of three |
| BLAKE3, `std.hash.blake3_derive_key` | released | | in BINSEC's list | **take**: the relay's challenge needs just this |
| Ed25519, X25519, HKDF, ChaCha20 (`chacha20_block` is public), AES-GCM | released | | in part, as its README says | **take**. The verifier says it refuses non-canonical forms and small-order keys: to be compared with `verify_strict` before use |
| One AES block, for QUIC's header protection | **private** in `std.crypto` | | | **missing**: every Initial packet needs it. A wish is drafted; the way agreed to is that our fork opens upstream's own function (`../iroh-seam.md`), which is the coordinating session's to give out |

### `QuicTlsSession` against what iroh needs

| Has | Lacks |
|---|---|
| Both roles; handshake bytes in and out per level; secrets out per level; no change-cipher-spec | Raw public keys, on both sides |
| Transport parameters both ways; ALPN required, with its own error | The hybrid group; its private values are 48 bytes long |
| Asks for a client certificate and checks it | A client asked for a second hello (HelloRetryRequest) fails. iroh itself does not do that to a client whose first group has a share |
| Next secret for a key update; session tickets read | The TLS exporter. Optional: only the relay's shortcut uses it |
| Wipes its states | A 0.0.23 or 0.0.25 build: not tried |

Two things to change if it is taken:

- **`QuicVerifyMode.InsecureSkipVerify` has to go**: no way to switch the check off belongs in ours.
- **The server gives out its 1-RTT read secret before the client's certificate is checked.** TLS allows that, but the caller must not use it before `handshake_complete` (RFC 9001, 5.7). Ours holds it back.

### The C way, for comparison

Not wanted in what ships. It would save QUIC and its TLS (7,000 to 10,500 lines by `plan.md`): `../upstream.md` section 8 has raw keys working in a probe of 29 lines of C and puts the whole at 300 to 500 lines.
It costs two foreign C libraries to build, ship and update on every platform. ngtcp2 also has no part of iroh's multipath or NAT traversal that we know of, so stage 2 would have no base.

## Outside repositories

| Repository | METADATA | What to find out | Verdict |
|---|---|---|---|
| **`deepso7/bquic`** | MIT, pushed 27 Dec. By file names: connection, server and client handshake, transport parameters, TLS of its own, recorded clients, an interop and speed folder against ngtcp2 | loss recovery, congestion control, key update, wipes, whose cryptography | **open; first to read** |
| `CapacityLove/blood-net` | MIT, 24 Dec: "QUIC, HTTP/3, WebTransport, WireGuard, SSH. No C, no FFI. Experimental, unaudited". GitHub counts it as Go | how much is Blood, tests | **open** |
| `DwieDave/bquic` | MIT, 27 Dec: "QUIC in Blood. Pre-alpha". GitHub counts mostly C; it names ngtcp2 | whether there is a protocol of its own | **open** |
| `tomharmon/biroh` | "iroh written in blood", 27 Dec. **No licence shown** | whether there is code | **open. Without a licence nothing may be copied**, only read |
| `tomharmon/b2ppanda` | "p2panda in blood", no licence shown | | not needed |
| `thevilledev/blood-pq` | MIT: ML-KEM, X-Wing | | **leave**: ours is in use |
| `0xMassi/blood-tls`, `jamesward/blood-fetch`, `moxw/bloody-impersonate`, `ahmethacibalgil/blood-tls-client` | MIT; TLS clients for HTTPS | | **leave**: no server's half, no QUIC in their descriptions |
| `intentic/intentic` | has files named `quic.blood`; one of its packages names ngtcp2 | | **leave** unless the first two fail |

## Plan that follows, and what would change it

| Part | Base | New lines, estimate |
|---|---|---|
| Relay client | upstream's WebSocket frames, `blake3_derive_key`, `blood/net/secure` | 400 to 500 |
| TLS for QUIC | as `../iroh-seam.md` has it: a handshake of iroh's own under `blood/net/iroh/`, over the public parts of `blood/net/tls`, which stays as it is. Its states and messages after `QuicTlsSession`, PR 4854 and PR 2494's server's half | 1,000 to 1,500, as `plan.md` has it; less if upstream's code can be moved over whole |
| QUIC v1 | **undecided**: an outside port if it holds, else ours after noq's | 1,000 to 2,000 around a port; 6,000 to 9,000 without |

The seam that `../iroh-seam.md` proposes is accepted as it stands.

## The real thing to test against, RAN

- iroh 1.7.0 built here from crates.io with the old lock file (`checks/net/iroh`, taken back from before 4d9777ce, unchanged). On loopback: a plain QUIC peer dials it, it dials a plain peer, 16 MiB each way, the wrong key refused. The same three results as on 26 December.
- iroh-relay 1.7.0 built here with its own lock file and run on loopback (`checks/net/iroh/relay`): it takes `iroh-relay-v2`, also when all three are offered, then sends the challenge as `iroh-wire.md` read it (one binary message, type 0 and 16 bytes); without a subprotocol it answers 400. No client has logged in to it yet.

## Downloads

| What | From | SHA-256 |
|---|---|---|
| iroh 1.7.0 and its crates | crates.io, `--locked` | by `checks/net/iroh/Cargo.lock` |
| iroh-relay 1.7.0 | static.crates.io | `36c6094088fb626a7019c419a4fff6ee53d99aeab06146d3df173ec2c5e962aa`, as in the lock file |
| Blood 0.0.23, linux-x86_64 | upstream's release | `22bc7b4896607dfc0d69dab91db54416b94367b81646e77d12054f682866ec9a`, as in `plan.md` |
| Blood 0.0.25, linux-x86_64 | upstream's release | `0c5e90877eda2a174500dbe02f37b35b0c5e771a7e60919b3eb42cb517fd7e84`; compared with nothing published. Not used yet |

## For the owner

Nothing yet.
