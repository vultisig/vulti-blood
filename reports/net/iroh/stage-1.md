# iroh in Blood, stage 1: works with the real iroh through the real relay, on this machine

2026-12-27, Linux x86-64, upstream's Blood 0.0.23, libllvm, release. **Unaudited; nothing ships.** RAN = run here, READ = read in source.

## Answer

**Blood and the real iroh 1.7.0 connect with each other through the real iroh-relay 1.7.0, each as the one that dials and the one that is dialled** (RAN), and by plain UDP too: Ed25519 raw public keys on both sides, X25519MLKEM768, vulti-net's protocol name and first byte on one two-way stream.
All of it on 127.0.0.1, with a relay that speaks plain HTTP. **The app cannot use it yet:** the public relays want HTTPS, and what keeps a connection to the relay alive and comes back to it is not written. Stage 2 is not begun.

## RAN against the real things

16 MiB there and back each time, every byte compared.

| | |
|---|---|
| `relay-live.sh`: Blood to Blood, Blood to iroh, iroh to Blood, iroh to iroh, through a relay with version 2 of its protocol and one with version 3 | 8 of 8 |
| `live.sh`, by UDP: the same but iroh to iroh; a plain peer (iroh's `noq`) with X25519 alone, both ways; a wrong key, refused by Blood and by iroh ("error 48") | 7 of 7 |

When Blood dialled iroh, it went through one change of keys in the transfer.

## Speed (RAN, `speed.py`, 11 rounds, the pairings in turns)

Medians, with the least and the most. 4 cores shared by both ends and the relay.

| Way | Dials | Is dialled | Connect, ms | 16 MiB there and back, ms | CPU of the dialler, ms | CPU of the other, ms |
|---|---|---|---:|---:|---:|---:|
| UDP | Blood | Blood | 1.0 (0.9 to 1.4) | 56.6 (55.2 to 58.5) | 78.0 (76.4 to 79.9) | 47.7 (45.8 to 49.0) |
| UDP | Blood | iroh | 1.3 (1.2 to 1.4) | 73.6 (71.0 to 77.9) | 91.5 (89.8 to 94.5) | 101.8 (98.0 to 106.5) |
| UDP | iroh | Blood | 1.4 (1.3 to 1.6) | 78.4 (75.0 to 81.8) | 113.9 (108.7 to 117.7) | 50.7 (49.2 to 52.1) |
| UDP | iroh | iroh | 1.7 (1.4 to 2.3) | 106.7 (74.6 to 129.2) | 97.7 (93.3 to 103.7) | 71.9 (69.1 to 76.3) |
| relay | Blood | Blood | 2.0 (0.9 to 2.2) | 102.0 (89.4 to 114.5) | 97.7 (94.3 to 100.4) | 70.1 (66.4 to 74.9) |
| relay | Blood | iroh | 2.4 (1.4 to 2.9) | 124.0 (113.7 to 144.5) | 98.1 (92.4 to 102.0) | 123.6 (117.9 to 146.9) |
| relay | iroh | Blood | 1.9 (1.6 to 3.0) | 145.4 (135.3 to 190.9) | 160.0 (150.0 to 194.9) | 64.9 (63.0 to 74.8) |
| relay | iroh | iroh | 2.2 (1.8 to 3.2) | 206.6 (153.7 to 238.6) | 155.3 (150.3 to 167.3) | 129.2 (119.2 to 137.3) |

Blood to Blood is faster than iroh to iroh in every column; connecting through the relay is level within the spread. **What this does not say:** the two sides are test programs, not the app; the CPU is that of the whole program, its start included; iroh runs tokio's threads and keeps its machinery for several paths, ours has one thread and one path; there is no loss, no delay and no TLS to the relay. Bad networks are where it can still turn round.

## Size (RAN): stage 1, relay only

What iroh adds to a program that has `blood/net`'s tailcat and TLS already: the same program with and without it, so that what both use counts once. Linux x86-64, release, stripped, bytes.

| Back end | tailcat and TLS | with iroh | iroh adds |
|---|---:|---:|---:|
| libllvm | 1,850,864 | 2,808,440 | **957,576** |
| clang | 1,787,960 | 2,772,792 | **984,832** |

In it are some 330 lines of the test program, and bquic's path for certificates, which we don't use and could take out. Not in it: HTTPS and coming back to the relay, the calls for the app, several paths. The Rust iroh was 11.8 MB in the Mac app (`../without-iroh.md`; another platform, all of its features), so the two are no comparison.
Source without tests: 13,344 lines of QUIC and its TLS, 12,863 of them bquic's, and 567 of the relay's client. Tests: 20,188.

## What was added to bquic

250 lines in two new files, `raw_key.blood` and `hybrid.blood`, and about 200 more in its own; `checks/net/iroh/changes.sh` shows each. Its path for certificates is as it was.

| | As iroh |
|---|---|
| Raw public keys in both directions (RFC 7250) | the dialler takes one key alone, and tells another "unknown CA"; the one dialled takes any key that is proved, and tells it only then |
| A client without a key | refused, "certificate required" |
| X25519MLKEM768, then X25519, a share for each | the same two; iroh also takes P-256 and P-384, ours does not |
| AES-256-GCM first, then AES-128, then ChaCha20; the server takes the client's first | the same |
| Server name, tickets | none sent. iroh offers tickets, which the app does not use |

Nothing can switch a check off.

## The relay's client

`blood/net/iroh/relay`, 560 lines without tests, no I/O inside. URLs and frames after biroh, credited in `THIRD-PARTY.md`; the WebSocket and the login were written here after RFC 6455 and iroh-relay's source.
It offers versions 3, 2 and 1 as iroh does, and signs the relay's URL from version 3 on. What iroh gives a connection up for, it does too, frames it doesn't know among them. The shortcut that saves a round trip over TLS is left out; the relay does without.

## Tests

- **587 of 587** (RAN): bquic's own 574 and 13 new: bytes cut in every way, impostors on both sides, every byte of either flight with a turned bit, shares that are none, configs that must be refused.
- The relay's client: 11 of 11: iroh's own vectors, a relay made here that speaks each version, pieces, a relay that breaks the rules in 14 ways, 3,000 runs of random bytes.
- **Broken copies: 36 of 36 caught** (`broken.py`): 18 of the handshake, 4 of where randomness comes from, 14 of the relay's client. Two more were missed until the networking session's hint: a client's ML-KEM key made of zeros, or of half its bytes. The code was right, the tests did not show it. At first six were missed, among them both checks of the signature: a turned bit had always broken the Finished message as well. Tests were added for each.

## For the owner

1. **Randomness, mended on 27 December.** Two things were not as in iroh, and now are:
   - *A server's keys all came from one secret.* bquic makes the seed of every connection from the endpoint's own, which stays in memory while it runs. Whoever read it later could have worked out the keys of every recorded connection that came in: no forward secrecy (RAN on the untouched bquic: a finished connection's X25519 key made again from what the endpoint holds). With raw public keys each connection now takes 32 bytes of its own from the system, by `Endpoint.add_random`; without them no connection begins. bquic's path for certificates is as it was, and is not used. For its author this is a finding; nothing is posted.
   - *ML-KEM's random bytes came from the handshake's seed*, by HKDF. Now they are drawn apart: 64 for a client, 32 for a server.
   What is still derived: X25519's private key and the hello's random, from one seed of 32 bytes that is drawn for that connection alone. iroh draws each. An onlooker can't tell unless HKDF-SHA256 is broken.
   **Our TLS to tailcat's relays still derives ML-KEM's bytes from the handshake's seed**, on the client, its only side: `blood/net/tls/hybrid.blood`, ours and not upstream's, which has no ML-KEM; it follows upstream's rule that all of a handshake comes from one seed. Go draws 64 fresh bytes there (READ, Go 1.27.5: `crypto/tls/key_schedule.go` calls `mlkem.GenerateKey768`). Told to the networking session.
2. **Stricter than iroh:** `std` refuses public keys outside the prime-order group; iroh, by its source, takes some. No key made in the ordinary way is one.
3. The check for a signature whose R is the identity, which iroh refuses, is written and **no test covers it**.

## Per target (decision 66)

The engine makes no call to the system: no sockets, no clock, no C. bquic's "not Windows" is about its own socket package (four libc functions), which was not taken. **Built and run on Linux x86-64 only**; Mac, iOS, Android, Linux arm64 and Windows are not tried.

The speed table is from before the change of 27 December to the randomness, which adds two calls to the system for each connection.

## Not checked

The clang back end; loss, delay and bad networks beside iroh; more than one change of keys, and one that we begin; wipes in freed memory; constant time; size; hostile input beyond what is above; a relay over HTTPS; a public relay. The AES for header protection is still bquic's copy of upstream's: the fork has a public one since today (`vulti/aes-block-0.0.23`), to be taken once it is on the branch all use.

## Next

1. The relay over HTTPS, by `secure.Channel`, with a certificate made here; then a few runs over a public relay with test keys.
2. Staying with a relay and coming back to it; more than one connection at a time; what the app calls (`vulti-net`'s few functions).
3. Bad networks beside iroh to iroh; size; wipes; a harness for the fuzzing session; the other targets.
4. Stage 2: several paths, NAT traversal.
