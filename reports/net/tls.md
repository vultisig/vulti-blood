# TLS to the relay in Blood (`blood/net/secure`)

**Since then X25519MLKEM768 is in** (`post-quantum.md`); what is said below about the key exchange is from before.

2026-12-26, Linux x86-64, upstream's Blood 0.0.23. **An experiment: nothing here ships, and no cryptographer has read any of it.** First part of parity stage 1 (`plan.md`). RAN = seen in a run
here, READ = read in source.

## Answer

**Blood and the real tailcat v0.8.0 work with each other over TLS through Tailscale's own DERP server** on 127.0.0.1, each as client and as server, with the relay's certificate checked by both.
The TLS is upstream's `tls` (Blood, "early pre-alpha and unaudited"); new here are 170 lines that carry it without a socket.

**Through a public relay too** (RAN once, 2026-12-26, libllvm, `checks/net/tailcat/public.sh`, test keys): over tailcat's `tc301a.ipn.dev`, its Let's Encrypt certificate checked against this system's roots, Blood dialled the real
server (up after 2.2 s, 100 kB each way in 0.7 s) and the real client dialled Blood (up after 0.3 s, 100 kB each way, SHA-256 equal). Of `tc301a` (32 ms) and `tc303a` (115 ms) Blood chose the nearer. The way out is this
environment's HTTPS proxy, which passes the TLS unread: the relay's own certificate came through.

| `checks/net/tailcat/tls.sh` (RAN, each back end) | |
|---|---|
| Blood dials the real server, 1 MiB each way on both ports; 64 MiB each way | same bytes |
| The real client dials Blood, 1 MiB each way, checking the relay by the same root | SHA-256 equal |
| A certificate for another host; one whose root is not among the system's | refused by Blood |
| The real client without the root | refuses, so it did check |

- `blood test`: 4 of 4, against upstream's own TLS server in memory: records cut in every way, 100,000 bytes each way, wrong host, unknown root, expired, noise, a goodbye.
- Broken copies: 6 of 6 caught (`checks/net/secure/broken.txt`). The first run caught 5 of 7: one test wrote over its own finding and was mended; one copy cannot be told apart with a server that
  says nothing before the client has finished, and was dropped.
- Over plain HTTP all is as before (`live.sh`, RAN on libllvm).

## Where it is not Tailscale's client (`derphttp`, READ)

| | Tailscale's | here |
|---|---|---|
| TLS | 1.2 and 1.3 | 1.3 alone |
| Key exchange | X25519MLKEM768, then X25519 | X25519, P-256, P-384: **not safe against a later quantum computer**. That is this hop alone; WireGuard's pre-shared key guards what is inside |
| A node with `InsecureForTests` | no check at all | refused (`NotSupported`) |
| `CertName`: another name than the host's, or `sha256-raw:` | supported | refused. The map the app uses has neither |
| A CA's certificate used as the server's own | taken | refused by upstream's `tls`. Go's `httptest` has such a one, so the test relay makes its own |
| Fast start (the relay's key in its certificate) | saves a round trip | the same (`secure/derpkey.blood`), once the chain has been judged. Without such a certificate, the slow start |
| Roots | the system's, and Let's Encrypt's built in | the caller's; on iOS the system judges the chain (`ios-roots.md`) |

## Speed (RAN, quiet machine)

| | Go | libllvm | clang | Blood / Go |
|---|---|---|---|---|
| Connect and handshake with the same Go relay, X25519 on both sides, 500 in a row | 749 us | 657 to 716 us | 671, 674 us | 0.9 |
| The same as Go does it of itself, with X25519MLKEM768 | 1236 to 1324 us | does not have it | | no comparison |

64 MiB each way, seconds: tailcat to tailcat 3.3 to 4.9 (12 runs, middle 3.9); tailcat dials Blood 2.3 to 4.1 (12 runs, middle 3.2; without TLS 2.8 to 5.3, middle 3.4); Blood dials tailcat 2.0 to 2.8 (4);
Blood to Blood 1.2 to 1.4 (4). **Two of the 22 other runs of "tailcat dials Blood" took 6.1 and 9.2 s.** All bytes came. The likely cause is loss at the relay, which Blood mends one hole a round trip for want of SACK (in since then, `tcp6.md`; those runs were not repeated)
(stage 2); that is not proven.

## Not covered

- More than one run and one direction each through a public relay, and large transfers there (not wanted: politeness); macOS, iOS, Android.
- Constant time and residue: **not checked**, neither here nor in upstream's `tls`. The seed is wiped by the caller; the channel's keys by upstream's `close`.
- WebSocket. Choosing a relay and joining again: the rest of stage 1.

## Run

`checks/net/tailcat/README.md`. `tls` is upstream's package at v0.0.23; since decision 29 a copy with a patch for iOS, `blood/net/tls` (`ios-roots.md`). Without a judge the patched parts are not used.
