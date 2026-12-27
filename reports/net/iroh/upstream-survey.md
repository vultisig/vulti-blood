# What exists in Blood for an iroh: take, adapt, leave

2026-12-27, for decision 64. **Unaudited; nothing ships; of our own no protocol code is written yet.** READ = read in source. RAN = run here. METADATA = seen only in GitHub's search results.

## State of this survey: a base for QUIC is chosen; one repository could still matter for stage 2

- anomalyco/blood is READ: v0.0.25, `dev` at eec87c7c, 469 branches by name, issues and pull requests by title, four pull requests' code.
- `deepso7/bquic` at fe89e484, `DwieDave/biroh` at 3765cccf (both of 27 December), `CapacityLove/blood-net` at cfdd5ba5 and `blood-rtc` at aae69f6f (both of 24 December) are READ, after the user allowed each.
- **METADATA only**, as this session has no leave to read them: `DwieDave/bquic`, `tomharmon/biroh`. Not fetched another way.
- Of the Blood code below only `deepso7/bquic` was run here, its own 574 tests; `CapacityLove`'s `quic` with its `vtls` and the part of `DwieDave/biroh` without C were typechecked. A run of the tests on upstream's unmerged branch was refused as well. Upstream's own claims are marked as such.
- GitHub's search does not know Blood as a language. Found by topic (1,043 repositories, one word list over them), by name and by code search. A project with neither topic nor telling words is missed.

## Answer so far

1. **Upstream has no QUIC in Blood**, neither released nor on `dev`. `pkg/quic` is a C layer over ngtcp2 and OpenSSL. No issue asks for one in Blood.
2. **Upstream has written TLS for QUIC in Blood and not merged it**: `pkg/tls/quic.blood`, 900 lines, on the branch `bn/pr10-tls`. Both roles, client certificates, secrets per level: the best of upstream's, and second to point 4.
3. **Raw public keys (RFC 7250) exist nowhere upstream**, and no issue or pull request asks for them by name.
4. **Two whole QUICs in Blood without C were read and compared; `deepso7/bquic` is taken.** It is MIT, with no C in its engine, and takes the place of the 6,000 to 9,000 lines the plan had for a QUIC of our own. It has no raw public keys, no client certificates, no post-quantum group and one path only; those are ours to add.

## Upstream, READ

Licence MIT throughout. "Early pre-alpha and unaudited", in its own words.

| Find | State | Lines, tests | Constant time | Verdict |
|---|---|---|---|---|
| `pkg/tls` | released | 14,526; 530 tests | upstream checks parts by BINSEC and ctgrind; its README lists the gaps | **have it**: `blood/net/tls` is v0.0.23 with our patch |
| `pkg/tls/quic.blood`, `QuicTlsSession` (PR 3141, closed; one commit, 8dfda551c, on `bn/pr10-tls`) | not merged; the QUIC part is not in the titles of the pieces it was split into | 900; 13 tests beside it, 632 lines, client certificates included | no claim found | **second choice** after `bquic.tls`, below; kept for its client-certificate states |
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

## `deepso7/bquic`, READ

v0.2.0 and later, at fe89e484. "Experimental, unaudited, and not ready for production", in its own words. Upstream's parts in it are named in its `THIRD-PARTY-NOTICES.md`.

| Part | Lines without tests | Tests | Verdict |
|---|---:|---:|---|
| `pkg/bquic`: packets, streams, loss, CUBIC, key update, address moves; no socket, clock or randomness inside | 9,595 | 495 | **adapt** |
| `pkg/bquic/tls`: a TLS 1.3 handshake over CRYPTO bytes, on the public parts of upstream's `tls` | 3,268 | 79 | **adapt**, before upstream's `QuicTlsSession`: it is made for this engine and is the shape `../iroh-seam.md` asks for |
| `pkg/bquic/io`: UDP client and server, four libc functions, no C code | 2,419 | 113 | **leave for stage 1**, which has a relay in UDP's place; look again for stage 2 |
| `pkg/bquic/cores` | 131 | 4 | **leave** |
| `interop`: against quinn, ngtcp2 and aioquic, with each datagram lost in turn | | | **take the idea**; our peer is iroh itself |

**On our side of the compiler:** it pins Blood 0.0.20. In a copy, over `blood/net/tls` instead of upstream's `tls`, 0.0.23 refuses 4 definitions, 3 of them for want of the hybrid group. With 5 lines changed `blood check` passes (RAN; engine and TLS, without tests; nothing executed).

| iroh needs (`../iroh-wire.md`) | There | To do |
|---|---|---|
| Both roles; a ClientHello over several Initials; 8-byte connection ids; ALPN required | yes; 64 KiB of CRYPTO held at most | |
| Following key updates | yes | test beyond 999 packets, both ways |
| Unknown transport parameters and grease | skipped, repeats refused | |
| CUBIC, as iroh runs by default | yes | compare with noq on bad networks |
| The server uses 1-RTT data only after the client's Finished | yes, the key is held back until then | |
| Raw public keys, client certificate asked for and checked | **no**: X.509, the server's side alone | both sides; follow PR 4854 for the messages |
| X25519MLKEM768 | **no** | from `tls/hybrid.blood` and `blood/mlkem`; the server's half is new |
| No server name sent | **no**: a name is required | the expected key takes its place |
| A relay where UDP was | addresses are `SocketAddr` | a made-up address for each peer, as iroh does itself |
| Multipath, NAT traversal, moving as a client | **no**, one path; a client that tries other paths is not answered | stage 2, ours |
| Tickets | has them, both sides | off: the app uses none |

**Secrets:** the keys are in types that cannot be dropped, only wiped, and are filled in on the heap to leave no copy on the stack. It names one place where a copy may stay, P-256, which iroh does not need. To be measured all the same.
**Constant time:** its one primitive of its own is upstream's bitsliced AES, changed to do 8 blocks at once for header protection. `../iroh-seam.md` wants our fork's function there: replace it, then see if the lost batching costs speed.
**Speed:** its README puts it level with or ahead of quinn on most rows, on its author's machines. Not measured here.

## The choice of a QUIC: `deepso7/bquic`, against `CapacityLove`'s `quic`

Both MIT, both without C, both unaudited by their own word. READ, but where it says RAN.

| | `deepso7/bquic` | `CapacityLove/blood-net/quic` with `blood-rtc/vtls` |
|---|---|---|
| Engine, lines without tests | 9,595 | 3,284 |
| TLS under it | 3,268 of its own, on the public parts of the `tls` we have | a fork of the whole of upstream's `tls`, about 16,300: a second TLS beside `blood/net/tls`, or our work to merge the two |
| Tests | 574 | 14 for the engine, some of them long random runs; none in `vtls`; its comparison with Go is a script |
| Tried against, by its own word | quinn, ngtcp2, aioquic. iroh's `noq` is a fork of quinn's | quic-go, ngtcp2 |
| `blood check` on 0.0.23 (RAN) | 5 lines to change, over `blood/net/tls` | none, over its own `vtls` |
| Raw public keys | no | no |
| Client certificates | no | in `vtls`, X.509 |
| X25519MLKEM768 | no | **yes, both roles** |
| Client moves to another address | no | **yes** (`migrate`) |
| Multipath | no | no |
| Secrets | types that cannot be dropped unwiped, on the heap | wiped by hand; keys are plain values that are moved and copied. `Keys.wipe` leaves the AES round keys of header protection, and the key made from them stays on the stack |
| A switch that takes any certificate | none | `accept_any_certificate` |
| Large sends | many packets sealed at once, GSO | one packet a time; its author's figures are 464 MB/s to itself, 326 for quic-go |

**`deepso7/bquic` stays the base.** What decides: it sits on the TLS we have, its handling of secrets is close to what `../wipes.md` asks, and it brings forty times the tests.
What it lacks beside the other is smaller than what the other lacks beside it: the hybrid group is mostly in `blood/net/tls` and `blood/mlkem` already, and iroh moves by multipath, which neither has. The price is about 6,000 lines more to carry; the size in bytes is to be measured, not guessed.

**From `CapacityLove`, as a guide:** `vtls` for the server's half of the hybrid group and the client's certificate in a QUIC handshake, the tests "hostile peers" and "random use never ends a connection", and `migrate`.
**Its AES** is upstream's bitslicing copied, as `bquic`'s is: 16 blocks a pass for one mask. It settles nothing about our fork's open function.
`wireguard/` there (1,128 lines, 26 tests) is noted for the networking session, not judged here.

## `DwieDave/biroh`, READ

v0.3.0 at 3765cccf, MIT, Blood 0.0.23 as ours. "Pre-alpha: don't protect anything with it." It says it works with iroh 1.7.0 both ways, by relay and direct; its tests against iroh pass and test nothing when the Rust program is missing. Not run here.

| Part | Lines without tests | Verdict |
|---|---:|---|
| `identity.blood`: keys, their text forms, signatures | 190 | **adapt**: what iroh's strict check refuses it refuses, and keys outside the prime-order group too, which iroh takes |
| `relay.blood`: relay URLs, login, frames; test cases from iroh's own | 259 | **take**, with version 2's login added |
| `live/link.blood`, `wire.blood`, `tunnel.blood`: dialling the relay, WebSocket, login, coming back, proxies | 725 | **adapt** onto `secure.Channel`; its TLS is OpenSSL's |
| `live/home.blood`: which relay is nearest | 107 | **adapt**, beside `relaymap` |
| `live/dial.blood`, `direct.blood`, `discovery.blood`: racing addresses, choosing paths, the public address from the relay | 766 | **stage 2, adapt**: the choice among paths. The frames themselves are in its `bquic` |
| `punch.blood` | 207 | **leave**: its author's own protocol, not iroh's |
| `live/live.blood`: the endpoint | 1,356 | **as a guide**: 88 lines of it name its `bquic` |
| `live/server.blood`, `crew.blood`, `lookup.blood`, `record.blood` | 1,705 | **leave**: the app runs no relay and looks nothing up; the relay to test with is iroh's own |
| `roots.blood` | 2,758 | **leave**: we have the system's roots |
| `interop/src/main.rs`, a Rust program on iroh 1.7.0 | 640 | **take the idea**, and cases for ours |

The part without C (keys, relay frames, records, the service's types) passes `blood check` on 0.0.23 unchanged (RAN).

**Where it is not iroh, and ours has to be:**

- **It offers relay protocol 3 alone; iroh offers 3, 2 and 1.** A relay without its public URLs in its settings has no version 3 and answers such a client with 426 (RAN, `checks/net/iroh/relay/hello.py`). What n0's relays offer we have not looked at.
- The accepting side gives its addresses only after the app says `trust`; iroh does so at once.
- An unknown relay frame is passed over; iroh takes it for an error and connects again.

It carries three licences that we would carry too: iroh's (MIT), Tailscale's (BSD-3-Clause, for `link.blood`) and its own.

## Other outside repositories

| Repository | METADATA | Verdict |
|---|---|---|
| **`DwieDave/bquic`** | MIT; the QUIC under `biroh`, with OpenSSL. By `biroh`'s calls it has multipath, iroh's NAT traversal and raw keys. How much of it is Blood is not known | **open; next to read.** Not the transport, since what ships has no foreign C; but its multipath may be stage 2's base |
| `tomharmon/biroh` | "iroh written in blood". **No licence shown**: nothing could be copied | **leave** |
| `thevilledev/blood-pq` | MIT: ML-KEM, X-Wing | **leave**: ours is in use |
| `0xMassi/blood-tls`, `jamesward/blood-fetch`, `moxw/bloody-impersonate`, `ahmethacibalgil/blood-tls-client` | MIT; TLS clients for HTTPS | **leave**: no QUIC in their descriptions |

## Plan that follows, and what would change it

| Part | Base | New lines, estimate |
|---|---|---|
| Relay client | `biroh`'s `relay.blood` and `link.blood`, upstream's WebSocket client (it offers one subprotocol, so iroh's three need a change), `blood/net/secure` | 200 to 400 around about 1,000 taken over |
| TLS for QUIC | `bquic.tls`, moved to `blood/net/iroh/`, over `blood/net/tls`, which stays as it is; raw keys on both sides, the client's certificate, the hybrid group | 600 to 1,000 |
| QUIC v1 | `bquic`'s engine, 9,595 lines, in `blood/net/iroh/quic` since 27 December: its 574 tests pass here (RAN) | 200 to 500 for stage 1 |
| Stage 2 | multipath and NAT traversal in that engine; `biroh`'s choice of paths | not estimated before `DwieDave/bquic` is read |

The seam that `../iroh-seam.md` proposes is accepted as it stands.

## The real thing to test against, RAN

- iroh 1.7.0 built here from crates.io with the old lock file (`checks/net/iroh`, taken back from before 4d9777ce, unchanged). On loopback: a plain QUIC peer dials it, it dials a plain peer, 16 MiB each way, the wrong key refused. The same three results as on 26 December.
- iroh-relay 1.7.0 built here with its own lock file and run on loopback (`checks/net/iroh/relay`): it takes `iroh-relay-v2`, also when all three are offered, then sends the challenge as `iroh-wire.md` read it (one binary message, type 0 and 16 bytes); without a subprotocol it answers 400. No client has logged in to it yet.

## Downloads

| What | From | SHA-256 |
|---|---|---|
| DwieDave/biroh, source | GitHub, commit 3765cccf297d17669d231ab065266584ecd7a9f0 | by the commit |
| CapacityLove/blood-net, blood-rtc, source | GitHub, commits cfdd5ba5ae86910d6743896c00a32e84411c2158 and aae69f6f1c0e54b8350743e010da30780a8ee319 | by the commits |
| deepso7/bquic, source | GitHub, commit fe89e48440800beaf375b17074bf560dd1ab2761 | by the commit |
| iroh 1.7.0 and its crates | crates.io, `--locked` | by `checks/net/iroh/Cargo.lock` |
| iroh-relay 1.7.0 | static.crates.io | `36c6094088fb626a7019c419a4fff6ee53d99aeab06146d3df173ec2c5e962aa`, as in the lock file |
| Blood 0.0.23, linux-x86_64 | upstream's release | `22bc7b4896607dfc0d69dab91db54416b94367b81646e77d12054f682866ec9a`, as in `plan.md` |
| Blood 0.0.25, linux-x86_64 | upstream's release | `0c5e90877eda2a174500dbe02f37b35b0c5e771a7e60919b3eb42cb517fd7e84`; compared with nothing published. Not used yet |

## For the owner

Nothing yet.
