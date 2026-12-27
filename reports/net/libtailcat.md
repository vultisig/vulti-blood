# libtailcat's C interface over the Blood tailcat

2026-12-26, for the first Mac build (decision 27). An experiment; no cryptographer has read it. `blood/net/libtailcat` makes a static library with the functions of `tailcat.h` (ABI 1, tailcat v0.8.0): the app's Swift calls it unchanged. **Works on Linux, both ways, with the Go library through the same header. Never run on a Mac.**

Blood does the work; `tc.c` (250 lines) does what a Blood export cannot: NULL, malloc'd strings, starting a thread. Each client or server has one thread, its connection to the relay.

## Every function

App: the Mac app calls it.

| Function | App | State |
|---|---|---|
| `tc_token_new`, `tc_token_cancel`, `tc_close`, `tc_free` | yes | done |
| `tc_key_generate`, `tc_address_parse`, `tc_info` | yes | done |
| `tc_client_new` | yes | done; `derp_map_url` is taken and not used |
| `tc_server_new` | yes | done; `region_id`, `derp_map_url`, `udp_idle_timeout` are checked and not used |
| `tc_server_start` | yes | **differs**: without `region` it fails (TC_FAILURE) where Go fetches a map and chooses. The app chooses itself, and falls back to this only if it could not fetch the map |
| `tc_server_listen`, `tc_listener_accept` | yes | done for TCP; UDP fails (TC_FAILURE) |
| `tc_client_dial` | yes | done for TCP; UDP fails. **Differs**: an address without its relay's details fails; the app's addresses have them |
| `tc_conn_read`, `tc_conn_write` | yes | done |
| `tc_client_disco_ping` | yes | done: the direct address, or the relay |
| `tc_conn_close_write`, `tc_abi_version` | Android | done |
| `tc_conn_readable`, `tc_client_ping`, `tc_server_allow_client`, `tc_drain` | no | done |
| `tc_address_resolve` | no | **differs**: only for an address that has its relay's details; no map is fetched |
| `tc_build_info` | no | **differs**: `"go":null` |

None is missing. One more, in a header of its own, is for iOS: `tc_set_chain_judge` (`ios-roots.md`).

A Go client's `tc_client_disco_ping` to a Blood server is answered, so an app of today shows its route. The `error` texts of a broken connection are shorter than Go's (no addresses in them). Closing a client or server while its thread asks DNS waits for DNS; relays whose map gives an IPv4 address, as tailcat's do, are not looked up.

The system's roots are kept for 5 minutes for the whole process, as reading them took 105 ms at each connection on a Mac. Go keeps them for good on Linux; on a Mac it reads none and asks the system at each connection, so there **a root the user distrusts can still count here for up to 5 minutes** (READ: `crypto/x509/root.go`, `root_darwin.go`). To the first tested connection on Linux: 1.2 ms, then 0.18 (before: 0.65 each). On a Mac: `python3 checks/net/libtailcat/roots.py OUT/libtailcat.dylib`, which needs no relay.

**Why a Blood client is slow on a far relay** (the Mac's item 2). RAN here with a relay 40 ms away from each side (`live.sh ... far 40 100 PAIR`, relay only): 100 kB there and back
0.5 s for Go with Go, but 0.6 to 8.3 s with Blood in the pair, much differing from run to run. The relay keeps 32 packets for a client and then drops the oldest (`queue_head` in its own counter): 6 to 31 a run,
and 20 for Go with Go too. Go mends many holes in one round trip (SACK); ours one a round trip. In the simulator without that queue the same transfers take 0.3 to 1.1 s. **With SACK and CUBIC (now in) as Go with Go: 0.65 to 0.82 s in the middle, against 0.65, and now and then 2 s in both** (`tcp6.md`). Not measured on the public relay.

**Connecting far from the relay** (the Mac's 6.4 and 6.3 s at 303 ms to the relay and back, with c88f3e44). RAN here, relay only, TLS, the relay the same time from both sides; the client's dial until it is open, then the first 2 kB there and back. The proxy that makes the distance hides the round trip of the TCP connection itself, so add one.

| To the relay and back | Go's client | ours before | ours now |
|---|---|---|---|
| 150 ms | 1.07 s, then 0.30 | 1.36, then 0.30 | 1.06, then 0.30 |
| 300 ms | 2.12 s, then 0.60 | 2.71, then 1.21 | 2.11, then 0.60 |

No timeout is waited out, and direct paths have no part in it. What is left are seven round trips to the relay, the same as Go's: TLS (1), hello and answer (2), WireGuard (2), TCP inside (2). About 1.2 s of the Mac's 6.4 were ours, by two causes, both mended: ours waited for the relay's HTTP answer and then for its server info (two round trips; Go waits for neither: `derp.md`, fast start), and began with one segment after a SYN sent again (`tcp6.md`; 0.6 s in the first exchange at 300 ms; not at 150).
Ours before was measured against a relay without the certificate for the fast start, which Tailscale's have; Go's numbers without it are 1.22 and 2.42, and ours now 2.42 as well (at 300 ms). The regression after the change: 30 of 30 runs (34 of 34 with the later mends and `relay-choice.md`), both back ends (the judge's test had to learn that the chain now has two certificates), and one session through the public relay tc301a: ping 68 ms, 100 kB there and back in 0.43 s.

**What was left after that** (the Mac's `relay-blood-vs-go.md`; its finding was right). Two more faults of ours, both mended: a SYN sent again still counted as a loss, so fast growth ended at 7 segments; and a side that only acknowledged for a while was taken for silent and began again with ten segments, where gVisor counts an ACK as speaking.
In the Mac's own logs the first shows in the largest messages: 25 kB one way took 1332 and 1280 ms with Blood, 617 and 626 with Go. RAN here at 306 ms to the relay and back, 12 connections each, in the middle: 70 kB there and back 1.85 s at first and 1.85 later, for Blood and for Go; 100 kB 3.08 at first (Go 2.46), later 2.46 (Go 2.46; before the second mend about 3.1). The rest is one round trip for packets the relay throws away: it keeps 32, and a flight of 100 kB has 40.

**Why the first message takes 1.0 to 1.3 s on the Mac and 0.6 here.** Not ours: Go's took 0.93 to 1.83 in the same runs. Both devices ran on one Mac, so its logs give every message's time one way (worked out here from `relay-probe/results`): messages under 1.4 kB took 302 ms at best, in the middle **435 with Blood (46) and 482 with Go (40)**, many near 500. Half a round trip here is always 306, as nothing but the delay is in the way. So the public way adds 0.1 to 0.2 s to most messages, for both. Where on that way (VPN, network, relay) was not looked into. We ask the system to send at once (TCP_NODELAY, by upstream's `std`), as Go does.

**"link: fingerprints differ when quiet"** (READ, `Link.swift` 125-144, and the Mac's log `fb-2-B`). No bytes are lost or exchanged: a connection gives them whole and in order, or breaks. The app compares fingerprints once nothing has moved for **1 s**, looked at every second. In that run the look came 1.003 s after the last movement, and the delta that made both equal came 1.018 s after it, as the answer to a sketch: there and back 0.6 s at best, mostly 0.9 or more.
So at this distance it is chance, with Go too (2 of 5 there). **No transport can make it go**; a faster one only makes it rarer. What does: not to wait at all, see the next part.

**No wait instead of 1 s** (the owner, 2026-12-27: "prefer not waiting"). `relay-choice/Link-no-wait.swift.patch`, for vulti 3f6bfc16 (`git apply --check` passes; **no compiler has seen it**). The second is a guess at "the other side has taken in what I sent". The order of the frames tells that exactly: a
fingerprint told after everything sent there was taken in. So a side now tells its fingerprint as soon as it has taken in what came, not at the next tick, and a difference that is left is followed at once. Where the order does not tell, the old second still holds. No new message, no more sketches, and it works with a device
that has the old rule. This is where the Mac's "0.37 s or 2.1 s" of a first sync of 1,000 logins comes from (`../handoff/mac/first-build-attempt-4.md`). RAN here as a model alone (`checks/net/link/model.py`: 1,000 records, 4,000 runs a line, 1 record in 4,096 hidden by a sketch, as in the app):

| One way | The slowest tenth begins at, today | With the patch on both sides | On one side alone |
|---:|---:|---:|---:|
| 0.5 ms | 1,242 ms | 7 ms | 1,080 ms |
| 20 ms | 1,310 | 88 | 1,137 |
| 150 ms | 1,826 | 608 | 2,618 |
| 400 ms | 2,792 | 1,540 | 3,622 |

The medians are the same: most syncs miss nothing. With the patch on one side alone nothing much is won, and on a far link the slowest twentieth is up to 0.9 s slower than today (9,000 runs: 3,047 against 2,397 ms at 150 ms): both devices want the new version. Android's `Link.kt` (261-273) has the same rule and wants the same change; not written. `docs/APP-PROTOCOL.md` says "nothing has moved for a second" and would need a line.

**A relay that is not trusted.** Go is silent about it too (RAN, `live.sh ... refused`): `tc_server_start` succeeds, the address is there, every wait ends in TC_TIMEOUT, "context deadline exceeded"; it writes one line to stderr. Ours gives the
same statuses at the same times, writes one line as well, and says why where an app can see it: the `error` text of whatever waited in vain has the reason after "context deadline exceeded: ", and a server's `tc_info` has one field more while it lasts, `relay_error`.
The app logs those texts for a dial as it is; for its server it would have to ask `tc_info` some seconds after the start. The reasons: no root certificates from this system and a relay that is not Let's Encrypt's either (macOS in a sandbox without `com.apple.SecurityServer`; never kept, asked again at the next try);
a certificate that is not trusted, for another host, or out of its time; no judge, or its no (iOS); a relay whose details ask for `CertName` or `InsecureForTests`. A relay that cannot be reached is told as Go does, without more.
Where the system's roots do not do, both try Let's Encrypt's, which are built in (`post-quantum.md`; the owner's word, 2026-12-26). Not on iOS.

**Many clients.** The app makes a new client for each dial. A server of ours had 64 places and kept each for 5 minutes of silence, so after 64 dials in that time nobody got in (RAN, `live.sh ... often`; Go keeps all for ever). Now 256, and when they are taken one without an open connection gives way after 30 s of silence.

**The Mac's 594 ms against 405** (1,000 logins, relay only): its library (fb6d7c4b) had the first SACK, which told ranges in bare ACKs only, and so waited out timeouts of 200 ms (`tcp6.md`). RAN here with that very commit: 6 of 40 transfers of 300 kB each way at once did. With the library of now 3 of 180 did, and over all sizes 9 of 600; Go, in the same test, 7 of 60 in one size and one dial that failed. Not yet timed again on the Mac.

If the library itself fails (a trap), the call gives TC_FAILURE and "internal tailcat failure", as Go's does for a panic; memory is lost then, and that client or server is of no more use.

## What ran (Linux x86-64, both back ends unless said)

| Check | Result |
|---|---|
| `same.py`: the same 494 calls to both libraries with nobody to answer: configurations, addresses, handles of every kind with tokens of every kind, NULL, waits that end by time, cancel and close. Status and text compared, addresses byte for byte | 494 of 494 the same |
| `live.sh`: server and client by either library, over TLS through Tailscale's own DERP server on 127.0.0.1: dial, info, 1 and 16 MiB both ways (SHA-256), 16 connections at once, half-close, cancel, a closed listener, refused ports, drain | Blood-Blood, Go-Blood, Blood-Go, Go-Go: all as expected, with direct paths and again with the relay alone; two homes behind routers: `direct.md` |
| a server that turns a client away, then allows it: 10 s to TC_TIMEOUT, then the same client gets in | as Go, each way |
| `live.sh ... again`: 60 rounds of server, client, connection, then closing the peers alone | threads and descriptors unchanged, memory +0.4 MB |
| 100000 listeners whose servers alone are closed | no handle left |
| CPU while 3 s of waiting | under 0.2 ms |
| every call from threads of 256 KiB of stack (macOS gives 512) | passes |
| `live.sh ... kept`: the system's roots are read once and kept for 5 minutes; a refused certificate has them read again at once | passes; also with a build that keeps them 1 s, and it fails with a build that ignores refusals |
| `live.sh ... refused`: six relays, trusted and not, to both libraries | the statuses are Go's, and the reason is told |
| `live.sh ... often`: 200 new clients, one after the other | all get in |
| `test-roots.sh`: a library built with `--test-roots` | does not link without `allow-test-roots.o`; a release has neither |
| `broken.py`: the first 17 broken copies of the library and an unbroken one (built-in back end) | 17 caught, the unbroken one passes. The first run missed 3: two of the tests were too weak, one said FAILED and ended with success; mended |

The first run of the live test found one real fault (the thread slept until its next timer if the node spoke while TLS was finishing) and two smaller ones (a second call had only what was left of the first one's 10 s; a relay lost after a server did not answer was never joined again). All mended, each with a test.

Not checked: machine code for constant time or left-over secrets (the C layer copies only what it hands to the caller; a text with keys is wiped in Blood after it is copied out, the caller's copy is the caller's); a Mac; a phone; the app itself.

## Size

The 16 functions the app calls, linked into an empty C program, unused parts dropped, stripped (`size.sh`, Linux x86-64):

| | static library | adds to the program | program, gzip |
|---|---|---|---|
| Go tailcat v0.8.0 (the app's build tags) | 23.4 MB | 19.4 MB | 7.1 MB |
| Blood | 6.2 MB | **2.1 MB** | 1.0 MB |

Not like for like: Go's has UDP, IPv6 outside and a garbage-collected runtime. Blood's runtime and `tls` are in the 2.1 MB; the first of them may be shared with the core's library if both are built as one.

## Features, as the app uses them

| | Go | Blood | |
|---|---|---|---|
| relay over TLS, its certificate checked | yes | same | TLS 1.3 alone; the relays all speak it |
| post-quantum key exchange with the relay | X25519MLKEM768 | yes, the same | `post-quantum.md` |
| WireGuard with the pre-shared key; TCP inside | yes | same | |
| relay lost, joined again | yes | same | |
| another relay of the region if one fails | yes | same | |
| nearest relay | the app's own code | same | |
| direct paths by IPv4, through routers, networks changing | yes | same | `direct.md` |
| direct paths by IPv6 | yes | yes, seen over a stand-in for the kernel's IPv6 alone | `parity-2.md`, "Direct by IPv6" |
| out through a proxy | yes | from the environment; **not** Windows' settings | `parity-2.md` |
| TLS 1.2 to the relay | yes | **missing** | `parity-2.md`, the table to go by |
| SACK, CUBIC | yes | yes | `tcp6.md` |
| UDP, exit nodes, hybrid mode, WebSocket to the relay | yes | missing | the app does not use them |
| `InsecureForTests` relays | yes | refused | on purpose |
| macOS roots | system | system, by upstream's `std.sys.TlsRoots` | untried |

## Building and trying it

    checks/net/libtailcat/build.sh FOLDER_OF_TAILCAT_H OUT      # OUT/libtailcat.a
    checks/net/tailcat-peer/loopback.sh python3 checks/net/libtailcat/same.py REAL.so BLOOD.so
    checks/net/libtailcat/live.sh REAL.so BLOOD.so PEER SCRATCH [blood-blood|go-blood|blood-go|alone-blood|again ...]
    checks/net/libtailcat/broken.py FOLDER_OF_TAILCAT_H REAL.so PEER SCRATCH
    checks/net/libtailcat/size.sh FOLDER_OF_TAILCAT_H GO.a BLOOD.a SCRATCH

`BLOOD.so` is the static library whole: `cc -shared -o X.so -Wl,--whole-archive libtailcat.a -Wl,--no-whole-archive -pthread -lm`. The Mac: `status.md`, "For the Mac session".
