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

**A relay that is not trusted.** Go is silent about it too (RAN, `live.sh ... refused`): `tc_server_start` succeeds, the address is there, every wait ends in TC_TIMEOUT, "context deadline exceeded"; it writes one line to stderr. Ours gives the
same statuses at the same times, writes one line as well, and says why where an app can see it: the `error` text of whatever waited in vain has the reason after "context deadline exceeded: ", and a server's `tc_info` has one field more while it lasts, `relay_error`.
The app logs those texts for a dial as it is; for its server it would have to ask `tc_info` some seconds after the start. The reasons: no root certificates from this system (macOS in a sandbox without `com.apple.SecurityServer`; never kept, asked again at the next try);
a certificate that is not trusted, for another host, or out of its time; no judge, or its no (iOS); a relay whose details ask for `CertName` or `InsecureForTests`. A relay that cannot be reached is told as Go does, without more.
**Go does one thing more: where the system's roots do not do, it tries Let's Encrypt's, which are built into it** (its line says so: "failed both system roots & Let's Encrypt root validation"). Ours has none built in, as decided for iOS (decision 29). So where the system gives no roots, Go may still reach a relay and ours does not.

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

Not like for like: Go's has UDP, IPv6 outside, port mapping and a garbage-collected runtime. Blood's runtime and `tls` are in the 2.1 MB; the first of them may be shared with the core's library if both are built as one.

## Features, as the app uses them

| | Go | Blood | |
|---|---|---|---|
| relay over TLS, its certificate checked | yes | same | TLS 1.3 alone; the relays all speak it |
| post-quantum key exchange with the relay | X25519MLKEM768 | **missing** | upstream's `tls` has no hook for it; `blood/mlkem` exists |
| WireGuard with the pre-shared key; TCP inside | yes | same | |
| relay lost, joined again | yes | same | |
| another relay of the region if one fails | yes | same | |
| nearest relay | the app's own code | same | |
| direct paths by IPv4, through routers, networks changing | yes | same | `direct.md` |
| direct paths by IPv6; port mapping on the router | yes | **missing** | the relay carries where only these would do |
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
