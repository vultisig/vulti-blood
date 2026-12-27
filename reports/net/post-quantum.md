# X25519MLKEM768 for the connection to the relay, and roots of our own as a fallback

2026-12-26, Linux x86-64, Blood 0.0.23. An experiment: **nothing here ships, and no cryptographer has read any of it.** Asked for by the owner. RAN = seen in a run here, READ = read in source.

## Post-quantum

- **It works with the real thing.** Go's TLS with its defaults agrees on X25519MLKEM768 with ours, and so does Tailscale's public relay `tc301a.ipn.dev` (RAN, one handshake). Every connection to a relay offers it, on iOS's path too.
- **What it protects:** the TLS around the relay's frames: who talks to whom, and the hello. The vault's data was under WireGuard and the app's own encryption already. **WireGuard inside is not post-quantum**, here as in Go; tailcat's pre-shared key in the address is what helps there.
- **ML-KEM is ours** (`blood/mlkem`, compared with libcrux in `reports/crypto/mlkem.md`), unchanged. X25519, HKDF and the key schedule are upstream's.

| | |
|---|---|
| `blood/net/tls/hybrid.blood` | all that is new: the client's shares, the secret |
| `blood/net/tls/vulti.patch` | the whole difference from upstream's `pkg/tls`, 218 lines added (50 of them the exporter, for iroh's login: `iroh/stage-1.md`); `checks/net/tls/upstream.sh` shows that there is no other |
| switch | `TlsHandshake.offer_hybrid`; without it the hello is upstream's, byte for byte. `secure` asks |

As Go does it (READ, `crypto/tls/key_schedule.go`): group 0x11ec first, then X25519 and P-256; two shares, the hybrid one (ML-KEM's key, then X25519's) and X25519 alone with the same key; the secret is ML-KEM's 32 bytes, then X25519's.
Go also offers P-384, P-521 and two more hybrids; ours does not. A server without the hybrid takes X25519 at once; one with P-256 alone asks for a second hello.

**ML-KEM's 64 random bytes are its own**, drawn beside the handshake's 32, as Go does (READ, `mlkem.GenerateKey768`) and iroh. Until 2026-12-27 they were made from those 32 by HKDF, a choice of ours; the session of the iroh port pointed at it. Nobody could
have told on the wire, and nothing stored depends on it. They are kept while the server is waited for and wiped with the seed; the 2400-byte key is not, it is made again. X25519's key still comes from the seed, as upstream makes it.
The hybrid cannot be asked for without them (`TlsHandshake.offer_hybrid`). RAN after the change: Go's server 7 of 7 on each back end, 227 of 227 tests, the library beside Go's on both, `road.py` 137 of 137.

| RAN, both back ends unless said | |
|---|---|
| Go's server with its defaults, the hybrid alone, X25519 alone, P-256 alone, P-384 alone, a turned bit in either half (`checks/net/tls/hybrid`) | 7 of 7: agreed on what they should, or no handshake |
| A vector from Go's `crypto/mlkem` and `crypto/ecdh`: the share, the secret, the secret of a spoiled ciphertext | the same |
| Answers too short, too long, half, or with a point that makes X25519's secret zero; a second hello asked for wrongly | refused (`hybrid_tests.blood`, 5 tests; one back end) |
| Broken copies (`checks/net/tls/broken.py`) | 13 of 13 caught; 3 got through at first, tests were added |
| Upstream's own tests over the patched copy | 532 of 532 (one back end), after the certificates were added to what a handshake can tell (`ClientConfig.keep_certs`, off unless asked for: at first they were always told, and 9 of upstream's tests that compare the whole result failed) |
| 500 handshakes with the relay's server, 3 runs, ms each | Blood **1.13 to 1.20** (libllvm), 1.11 to 1.24 (clang); Go with the hybrid 1.61 to 1.75, without 1.04 to 1.12 |

The rest after it, both back ends: 494 of 494 calls as Go's, live pairs, refused relays, iOS's judge 24 of 24, two homes: 30 of 30 runs.

Size: with the four roots below, the library grows by 0.14 MB (shared, Linux, before stripping).

**Not checked:** the machine code of ML-KEM as built into this library (constant time was read for other builds, `reports/crypto/mlkem.md`), and secrets left on the stack: keys, seeds and secrets are wiped where they are held, copies the compiler makes were not looked for.

## Roots as a fallback

The owner's word, 2026-12-26, after Go was seen to do it: a relay's chain is held against the system's roots **and Let's Encrypt's four** (ISRG X1 and X2, YE and YR), which are built in.

- **RAN on the real thing:** with no roots at all from the system, our client and server met through `tc301a.ipn.dev`, whose certificate is Let's Encrypt's; 100 kB there and back in 0.56 s. Offline: `checks/net/libtailcat/fallback.sh`.
- They are Tailscale's own copies (`net/bakedroots`). X1 and X2 are the same as this system's and as published. YE has the key that X2 has signed in the public relay's own chain (RAN, `openssl verify`). **YR I could compare with nothing**: its SHA-256 is in `letsencrypt.blood`, to be held against letsencrypt.org.
- Everything else is checked as before: the name, the time, the use, the signatures.
- Better than Go in one place: a root that a Mac's user has set to "never trust" stays refused, built in or not (READ: upstream's list of what the system distrusts is asked first; not run on a Mac).
- **Not on iOS.** There Apple alone judges, and a no is a no (decision 29). To change that takes the owner's word for iOS itself.
- If the system gives no roots and the relay's certificate is not Let's Encrypt's either, that is told as its own error.
- They end in 2035 (X1), 2040 (X2) and 2045 (YE, YR). A relay with another issuer needs the system's roots.
