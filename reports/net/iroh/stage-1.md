# iroh in Blood, stage 1: the QUIC speaks to the real iroh; no relay yet

2026-12-27, Linux x86-64, upstream's Blood 0.0.23, libllvm, release. **Unaudited; nothing ships.** RAN = run here, READ = read in source.

## Answer

**Blood and the real iroh 1.7.0 connect with each other over QUIC, each as the one that dials and the one that is dialled** (RAN), on 127.0.0.1 by plain UDP: Ed25519 raw public keys on both sides, X25519MLKEM768, vulti-net's protocol name and first byte on one two-way stream.
Not there yet: the relay, which is the only way the app starts, and all of stage 2. So the app cannot use this.

## RAN against the real iroh (`checks/net/iroh/live.sh`, 7 of 7)

| 16 MiB there and back, every byte compared | Connect | Transfer |
|---|---:|---:|
| Blood dials Blood | 1.5 ms | 56 ms |
| Blood dials iroh | 1.4 ms | 75 ms |
| iroh dials Blood | 1.4 ms | 77 ms |
| Blood dials a plain peer (iroh's `noq`) with X25519 alone | 1.1 ms | 75 ms |
| that peer dials Blood | 1.3 ms | not timed |
| Blood dials an iroh with another key | refused by Blood | |
| iroh dials a Blood with another key | refused by iroh, "error 48" | |

One run each, so **these are no speed table**, and iroh to iroh was not timed. When Blood dialled, it went through one change of keys in the transfer.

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

## Tests

- **583 of 583** (RAN): bquic's own 574 and 9 new: bytes cut in every way, impostors on both sides, every byte of either flight with a turned bit, shares that are none, configs that must be refused.
- **Broken copies: 14 of 14 caught** (`broken.py`). The first run caught 10. Among the four missed were both checks of the signature: a turned bit had always broken the Finished message as well. A test with impostors who sign with another key was added.

## For the owner

1. **Randomness for ML-KEM** comes from the handshake's one random seed of 32 bytes by HKDF, on the client as `../post-quantum.md` says, and now on the server too. iroh draws it fresh. Nobody on the wire can tell. A cryptographer should look at it.
2. **Stricter than iroh:** `std` refuses public keys outside the prime-order group; iroh, by its source, takes some. No key made in the ordinary way is one.
3. The check for a signature whose R is the identity, which iroh refuses, is written and **no test covers it**.

## Per target (decision 66)

The engine makes no call to the system: no sockets, no clock, no C. bquic's "not Windows" is about its own socket package (four libc functions), which was not taken. **Built and run on Linux x86-64 only**; Mac, iOS, Android, Linux arm64 and Windows are not tried.

## Not checked

The clang back end; loss and bad networks beside iroh; more than one change of keys, and one that we begin; wipes in freed memory; constant time; size; CPU; hostile input beyond bquic's own tests; the second AES, bquic's copy of upstream's, which is to go once the fork opens its own.

## Next

The relay client over `secure.Channel`, then both ends through a real `iroh-relay` here; the speed table with iroh to iroh beside it; a harness for the fuzzing session.
