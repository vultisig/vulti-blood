# Checks of blood/net/libtailcat

Report, and how to run each: `reports/net/libtailcat.md`. On a Mac: `reports/net/status.md`, "For the Mac session".

| | |
|---|---|
| `build.sh` | the static library, from any place that has `blood` 0.0.23 |
| `mac.sh` | on a Mac: build, compare, and one small run through a public relay |
| `same.py` | the same calls to Go's library and ours, nobody answering |
| `live.sh`, `live.py`, `again.py` | servers and clients by either library, through a relay here (root, Linux) |
| `homes.sh`, `homes.py`, `netlab.py` | two devices in two homes behind routers, all in namespaces of this machine (root, Linux): `homes.sh REAL.so BLOOD.so PEER SCRATCH nat\|hard\|noudp\|open\|lossy SERVER CLIENT`, about 1 minute |
| `broken.py` | broken copies, which those must catch; three at a time take about 5 minutes |
| `roots.py`, `kept.py` | how long the system's roots take, and that keeping them weakens nothing but for 5 minutes |
| `refused.py`, `often.py` | a relay that is not trusted, beside Go; a new client for each of 200 dials: `live.sh ... refused`, `... often` |
| `fallback.sh` | the built-in roots, with the test relay's in the place of one |
| `test-roots.sh` | a library for tests with a relay of one's own (`build.sh ... --test-roots`) cannot be linked by mistake |
| `far.py` | the relay far away: `live.sh ... far DELAY_MS KB PAIR` |
| `parity.py` | what a switch could change, each case with both libraries: restart, many clients, sleep, a mute relay, idle, proxy, TLS 1.2, output (`reports/net/parity-2.md`): `live.sh ... with python3 .../parity.py GO.so BLOOD.so real.json CASE PAIR` |
| `proxied.py` | the way out is a proxy, all four pairings; how often a relay that lets nobody in is tried: `live.sh ... proxied [CASE ...]`; the rules alone: `../proxy/run.sh` |
| `changed.py` | the system says that the network has changed: how soon the library goes to the relay anew: `live.sh ... changed`, with the road by `VN_ROAD` |
| `ends/ends.sh`, `ends/mac.sh` | the addresses told to the other device, against Go's own `LocalAddresses` on made-up systems, by each way we learn them; `mac.sh` on a Mac: the two ways there against each other |
| `last.py`, `stalled.py`, `stall.py` | last words of a client that ends itself at once; the same after a stall; a forwarder that can stand still, for tests elsewhere |
| `six.py`, `six.c` | direct by IPv6, Blood to Blood, over a stand-in for the kernel's: `live.sh ... six [CASE ...]` |
| `freed.py`, `freed.c` | keys and address in memory that is freed, by the C interface: `live.sh ... with python3 .../freed.py HEADERS LIB.a real.json`; for the road `../road/freed.py` (`reports/net/wipes.md`) |
| `builtin.py` | the relay map built in, and that a newer one wins: `live.sh ... builtin`; whether it is still of today: `../relaymap/list.py` |
| `judge.py` | the app's judge of certificates, a stand-in: `live.sh ... judge LIKE_IOS.so`, that one built with `CFLAGS=-DTC_NO_SYSTEM_ROOTS` |
| `judge-mac.sh`, `judge-mac.swift` | Apple's own, on a Mac; never compiled |
| `size.sh`, `size.c` | what each library adds to a program |
| `tc.py` | the header by ctypes |

PEER is `checks/net/tailcat-peer` built. Go's library: tailcat v0.8.0, `go build -buildmode=c-shared` (`c-archive` for `size.sh`) of `./cmd/libtailcat` with its `build-tags.txt`.

`often.py` fails now and then by one transfer over its "one in 20", and a rerun passes. Counted on 2026-12-26, 14 runs each, taken in turn, 2,800 transfers: 21
waited for a timeout of TCP's, with the library of the commit before `libtailcat.Trust` 28, with Go's own 734.
