# iroh in Blood, stage 1: works with the real iroh through the real relay, on this machine

2026-12-27, Linux x86-64, upstream's Blood 0.0.23, libllvm, release. **Unaudited; nothing ships.** RAN = run here, READ = read in source.

## Answer

**Blood and the real iroh 1.7.0 connect with each other through the real iroh-relay 1.7.0, each as the one that dials and the one that is dialled** (RAN), and by plain UDP too: Ed25519 raw public keys on both sides, X25519MLKEM768, vulti-net's protocol name and first byte on one two-way stream.
Also by HTTPS, and a connection goes on when its relay ends and comes back (RAN). All of it on 127.0.0.1. **The 15 calls the app wants are there since 2026-12-30 (`app.md`),** and no app has them switched on; no public relay was tried. Stage 2 is not begun.

## RAN against the real things

16 MiB there and back each time, every byte compared.

| | |
|---|---|
| `relay-live.sh`: Blood to Blood, Blood to iroh, iroh to Blood, iroh to iroh, through a relay with version 2 of its protocol and one with version 3 | 8 of 8 |
| `live.sh`, by UDP: the same but iroh to iroh; a plain peer (iroh's `noq`) with X25519 alone, both ways; a wrong key, refused by Blood and by iroh ("error 48") | 7 of 7 |

| `relay-tls.sh`, by HTTPS with certificates made for it (`relay/certs.sh`): the four pairings; a certificate for another name, one out of its time, one from an unknown root, refused by Blood and by iroh; a relay by another URL than its own, which lets both in by the login that TLS exports for | 12 of 12 |
| `exporter/run.sh`: what our TLS exports against rustls with each of its three suites and against Go, 6 cases each; nothing before the handshake is through and after the end | 24 of 24 |
| `relay-lost.sh`: the relay killed for 3 s, by HTTP and by HTTPS, or frozen for 9 s; the four pairings each | 12 of 12 go on |

When Blood dialled iroh, it went through one change of keys in the transfer.

## Speed (RAN, `speed.py`, 11 rounds, the pairings in turns)

Medians, with the least and the most. 4 cores shared by both ends and the relay.

| Way | Dials | Is dialled | Connect, ms | 16 MiB there and back, ms | CPU of the dialler, ms | CPU of the other, ms |
|---|---|---|---:|---:|---:|---:|
| UDP | Blood | Blood | 1.2 (1.1 to 1.4) | 57.4 (56.0 to 61.2) | 80.0 (77.4 to 83.2) | 48.7 (47.1 to 49.8) |
| UDP | Blood | iroh | 1.5 (1.3 to 1.6) | 77.0 (73.7 to 84.3) | 93.8 (89.7 to 99.6) | 105.2 (101.7 to 114.6) |
| UDP | iroh | Blood | 1.5 (1.4 to 1.8) | 80.3 (78.0 to 105.9) | 116.5 (112.9 to 121.5) | 50.5 (49.0 to 53.8) |
| UDP | iroh | iroh | 1.8 (1.7 to 2.1) | 107.7 (91.5 to 132.7) | 101.4 (96.6 to 115.0) | 75.3 (72.7 to 87.5) |
| relay, HTTP | Blood | Blood | 1.1 (1.0 to 2.5) | 102.9 (96.4 to 115.1) | 99.5 (95.9 to 109.6) | 71.4 (66.1 to 79.4) |
| relay, HTTP | Blood | iroh | 1.7 (1.4 to 3.2) | 124.0 (115.4 to 144.3) | 101.2 (97.7 to 107.0) | 126.4 (118.2 to 141.9) |
| relay, HTTP | iroh | Blood | 1.8 (1.7 to 2.3) | 152.7 (139.6 to 172.6) | 165.5 (154.8 to 186.4) | 68.5 (66.0 to 79.8) |
| relay, HTTP | iroh | iroh | 2.3 (1.9 to 3.1) | 194.7 (154.0 to 265.8) | 159.9 (153.4 to 181.9) | 131.2 (125.4 to 154.3) |
| relay, HTTPS | Blood | Blood | 2.0 (0.9 to 2.2) | 146.0 (135.5 to 163.4) | 131.0 (123.4 to 152.8) | 97.0 (91.1 to 110.5) |
| relay, HTTPS | Blood | iroh | 2.4 (1.4 to 2.6) | 168.8 (146.6 to 179.6) | 128.5 (115.9 to 130.5) | 155.1 (133.5 to 167.5) |
| relay, HTTPS | iroh | Blood | 1.8 (1.6 to 2.8) | 184.1 (173.4 to 199.8) | 189.7 (179.2 to 206.5) | 89.7 (87.2 to 98.8) |
| relay, HTTPS | iroh | iroh | 2.7 (1.7 to 3.5) | 292.2 (198.1 to 353.2) | 189.1 (177.6 to 206.6) | 164.1 (149.7 to 171.6) |

Blood to Blood has the better median than iroh to iroh in every column. **What this does not say:** the two sides are test programs, not the app; the CPU is that of the whole program, its start included; iroh runs tokio's threads and keeps its machinery for several paths, ours has one thread and one path; there is no loss and no delay. Bad networks are where it can still turn round.

## A relay that is lost (RAN, `relay-lost.sh ... 24 ended`)

One byte there and back every 100 ms, the relay killed and there again 3 s later. The longest wait for a byte, 24 rounds each, ms:

| Dials | Is dialled | Median | Most | Over 6 s |
|---|---|---:|---:|---:|
| Blood | Blood | 4,525 | 8,283 | 9 of 24 |
| Blood | iroh | 4,160 | 9,115 | 5 of 24 |
| iroh | Blood | 4,334 | 9,951 | 4 of 24 |
| iroh | iroh | 4,517 | 7,445 | 10 of 24 |

The same as iroh's within the spread. The long ones are where one side was back before the other: what it sent was lost, and QUIC's next probe came later. At first ours were slower, up to 15.8 s. Three things of iroh's were missing, and are in now: packets wait for the relay (64, as there); the time between QUIC's probes grows by 2 s at most, where bquic doubles it for ever; and a heartbeat every 5 s, **without which a quiet Blood to Blood connection would have ended after 30 s**.

The rules are iroh's (`relay/stay.blood`, READ in `relay/actor.rs` and `ping_tracker.rs`): 10 s for a dial; delays from 10 ms, doubled to 16 s, and as much again by chance; at once if the relay had answered a ping; a ping at once and after 15 s of silence, its answer due in 3 round trips, 0.5 to 5 s; 15 s for what waits to be sent. A relay frozen for 9 s is not given up by ours, and all pairings took the same 9 s. That one is given up when the answer to a ping is missing is tested with a made-up clock alone, not live.

## Size (RAN): stage 1, relay only

What iroh adds to a program that has `blood/net`'s tailcat and TLS already: the same program with and without it, so that what both use counts once. Linux x86-64, release, stripped, bytes.

| Back end | tailcat and TLS | with iroh | iroh adds |
|---|---:|---:|---:|
| libllvm | 1,850,864 | 2,808,440 | **957,576** |
| clang | 1,787,960 | 2,772,792 | **984,832** |

In it are some 330 lines of the test program, and bquic's path for certificates, which we don't use and could take out. Not in it, as it was measured before them: coming back to the relay, and the link (some 390 lines); the calls for the app, several paths. The Rust iroh was 11.8 MB in the Mac app (`../without-iroh.md`; another platform, all of its features), so the two are no comparison.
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
It offers versions 3, 2 and 1 as iroh does, and signs the relay's URL from version 3 on. What iroh gives a connection up for, it does too, frames it doesn't know among them. The login is made from what TLS exports, over HTTPS, or answers the relay's challenge.

## The link, and TLS to the relay

`blood/net/iroh/link`, 146 lines: `secure.Channel`, the TLS tailcat's relays have, around the relay's client; no I/O inside. On iOS the system judges the certificate, as there: not a word goes to the relay before its yes (tested in memory). Three differences from iroh, none of them on the way between the two devices, which has its own keys:

| | iroh | Ours |
|---|---|---|
| Roots | the released app has Mozilla's built in | the system's, as for tailcat |
| TLS 1.2 | taken | refused |
| A relay with `http:` | anywhere | on this machine alone |

**The login is iroh's first way now** (decided, as decision 55 has it): a signature of 16 bytes that TLS exports for this connection and our key, sent with the request; if the relay cannot use it, it sends its challenge as before and is answered. It wants TLS 1.3's exporter (RFC 8446, 7.5), 36 lines in `blood/net/tls/exporter.blood`: **new in the TLS**, read and taken in by the session that has it (e898a0aa), whose own checks pass with it; its handshake is no slower. Not measured: the new secret in freed memory. Its secret lives as long as the session, as in rustls, and is zeroed with the others.

## Tests

- **589 of 589** (RAN): bquic's own 574 and 15 new: bytes cut in every way, impostors on both sides, every byte of either flight with a turned bit, shares that are none, configs that must be refused.
- Staying with a relay: 8 of 8. The link: 4 of 4, against upstream's TLS server.
- The relay's client: 12 of 12: iroh's own vectors, a relay made here that speaks each version, pieces, a relay that breaks the rules in 14 ways, 3,000 runs of random bytes.
- **Broken copies: 68 of 68 caught** (`broken.py`): 18 of the handshake, 4 of where randomness comes from, 5 of iroh's timers, 16 of the relay's client, 13 of staying with it, 8 of the link, 4 of the exporter. Two more were missed until the networking session's hint: a client's ML-KEM key made of zeros, or of half its bytes. The code was right, the tests did not show it. At first six were missed, among them both checks of the signature: a turned bit had always broken the Finished message as well. Tests were added for each.

## For the owner

1. **Randomness, mended on 27 December.** Two things were not as in iroh, and now are:
   - *A server's keys all came from one secret.* bquic makes the seed of every connection from the endpoint's own, which stays in memory while it runs. Whoever read it later could have worked out the keys of every recorded connection that came in: no forward secrecy (RAN on the untouched bquic: a finished connection's X25519 key made again from what the endpoint holds). With raw public keys each connection now takes 32 bytes of its own from the system, by `Endpoint.add_random`; without them no connection begins. bquic's path for certificates is as it was, and is not used. For its author this is a finding; nothing is posted.
   - *ML-KEM's random bytes came from the handshake's seed*, by HKDF. Now they are drawn apart: 64 for a client, 32 for a server.
   What is still derived: X25519's private key and the hello's random, from one seed of 32 bytes that is drawn for that connection alone. iroh draws each. An onlooker can't tell unless HKDF-SHA256 is broken.
   Our TLS to the relays, tailcat's and these, did the same with ML-KEM's bytes; the networking session has mended it.
2. **Stricter than iroh:** `std` refuses public keys outside the prime-order group; iroh, by its source, takes some. No key made in the ordinary way is one.
3. The check for a signature whose R is the identity, which iroh refuses, is written and **no test covers it**.
4. **Roots (decided):** the system's, as for tailcat (decision 33: Let's Encrypt's four where there are none, not on iOS). The released app trusts Mozilla's list as it was built in. So a root that a company or a user has added counts here: it could see which devices talk through the relay and when, not what they say.
5. As in iroh, a relay that answers one ping and hangs up each time is dialled again without any delay.

## Per target (decision 66)

The engine makes no call to the system: no sockets, no clock, no C. bquic's "not Windows" is about its own socket package (four libc functions), which was not taken. **Built and run on Linux x86-64 only**; Mac, iOS, Android, Linux arm64 and Windows are not tried.

## Not checked

The clang back end; loss, delay and bad networks beside iroh; more than one change of keys, and one that we begin; wipes in freed memory; constant time; hostile input beyond what is above; a public relay; a proxy; a relay that is silent for more than 15 s, live. The AES for header protection is still bquic's copy of upstream's: the fork has a public one since today (`vulti/aes-block-0.0.23`), to be taken once it is on the branch all use.

## Where it stands, 28 December

Whole and pushed: the QUIC with iroh's keys, the relay by HTTP and HTTPS, both logins, coming back to a lost relay. **Not begun: the 15 calls; so the app cannot use it yet, and stage 1 is not done.** Paused until 30 December.

To go on: the calls are `road.second.Second` in `../iroh-back/road.patch`, with `stand.blood` there as the example; all state behind the handle of `open`, as in `libtailcat/direct.blood`. `checks/net/iroh/tool/tool.blood` has the loop of one connection over one relay, on one thread; it is to become several of each. `checks/net/iroh/README.md` says how to run every check.

## Next

1. The 15 calls the app's road wants (`../iroh-back.md`): sockets, threads, several connections, the choice of a home relay among iroh's as iroh makes it, a peer on another relay.
2. A few runs over a public relay with test keys.
3. Bad networks beside iroh to iroh; size again; wipes; a harness for the fuzzing session; the other targets.
4. Stage 2: several paths, NAT traversal.
