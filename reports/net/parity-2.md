# Go's tailcat against Blood's: what a switch would change

2026-12-27, on the networking code of main `642e5641`, Linux x86-64, for the owner's question: no regression when we switch. Go: tailcat v0.8.0 at `b9491c13`, built with the app's own tags (`scripts/build-tailcat.sh`).
RAN = run for this report, unless a date or a report is named. READ = read in the source. An experiment; no cryptographer has read any of the Blood.

## Answer

**42 rows: 28 matched, 7 differ, 7 missing.** Eight more things in the question are in neither: the app's Go library is built without them.

**Not ready to switch everywhere.** What a person would notice, the worst first:

| | Regression | Who meets it | What it costs them | What closes it |
|---|---|---|---|---|
| 1 | **No library for Android, Windows and Intel Macs** | everyone there | no switch there at all; they keep Go | Android: the NDK, a shared library and a judge of certificates, then all of this again there. Windows: linking on Windows, then the same. Intel Mac: upstream makes no static library for it |
| 2 | **No way out through a company's proxy** | Windows computers with a system proxy; any program started with `HTTPS_PROXY` | tailcat does not work where Go's did; the local network still does | CONNECT before TLS (about 100 lines), and Windows' own proxy settings |
| 3 | **TLS 1.3 alone** | networks whose filter opens TLS and speaks 1.2 to the inside | the same | a second TLS version: new protocol code, advised against. Or say so and accept it |
| 4 | **No direct path by IPv6** | homes and phones where only IPv6 gets through directly | slower, over the relay, never cut off | addresses from the system (upstream's `std` gives IPv4 alone), a second socket, STUN by IPv6: some days |
| 5 | **A changed network is looked for every 5 s**, Go is told | whoever moves between networks; phones | up to 5 s more; a phone's battery | the system's notice (`std.sys` has none), or a call from the app, which knows it already |
| 6 | **The library cannot read tailcat's relay map** | nobody with today's Swift and Kotlin, which read it and choose for themselves, but where no relay could be measured: Go then takes one by its own means | no relay at that start, tried again later | the app hands the map over: done in the Blood app (`0e7f66da`); for the Swift a patch that **nobody has compiled** (`relay-choice/`) |

Smaller, and not seen to matter: rows 3, 8, 22, 27, 33. **Nobody has checked the Blood for constant time or for secrets left in memory** (row 42): not a missing feature, but Go's has been in use for years and this has not.

**Where Blood is better** is at the end; two of those a person would feel: after sleep, and on a line that loses packets.

## The rows

### Reaching the other device

| # | | Go, as the app has it | Blood | | Seen |
|---|---|---|---|---|---|
| 1 | The app's functions, statuses and refusals | 16 used by the Swift, 17 by the Kotlin | the same calls | MATCHED | 494 of 494 calls the same, both back ends |
| 2 | Addresses (`tc...`), Go's read by Blood and the reverse | | | MATCHED | in row 1; `addresses.md` |
| 3 | An address without its relay's details | fetches the map | fails | DIFFERS, not met: the app's addresses have them | READ |
| 4 | A stored identity: the same address after a restart | | | MATCHED | all four pairings |
| 5 | A server started again: a new client; the client from before | 4.0 s; never (90 s) | 0.0 s; never | MATCHED, and quicker. The app makes a new client for each dial | all four |
| 6 | A client started again with its own key | 0.01 s | 0.01 s | MATCHED | all four |
| 7 | 60 clients at once, all held | 60 of 60, 8.4 s | 60 of 60, 1.1 s | MATCHED | all four |
| 8 | More than 256 clients | no limit | the idlest gives way | DIFFERS, not met: a vault has a few devices | READ |
| 9 | A client allowed or not, a port nobody listens on, nobody there | | | MATCHED; error texts are shorter | rows 1 and 40 |

### Relays

| # | | Go, as the app has it | Blood | | Seen |
|---|---|---|---|---|---|
| 10 | Tailscale's relay protocol over TLS 1.3, post-quantum key exchange | | | MATCHED | 60 of 60 live checks on each back end, all pairings |
| 11 | TLS 1.2 | yes | **no** | **DIFFERS** (regression 3) | a relay held to 1.2: Go came through, Blood did not |
| 12 | Through a proxy: `HTTPS_PROXY`, and Windows' settings | yes | **no** | **MISSING** (regression 2). On a Mac Go looks at the environment alone, which an app started from the Finder does not have | Go asked the proxy 4 times, Blood 0 |
| 13 | The relay's certificate: the system's roots, Let's Encrypt's beside them, a refusal told | | | MATCHED; on iOS the app judges (`ios-roots.md`), never run on a phone | 17 of 17, 3 of 3 |
| 14 | The relay map | read by the library, kept an hour | **by the app** | **DIFFERS** (regression 6): tailcat.dev has no TLS 1.3 | 67 of 67 without the road's part, 76 of 76 with it |
| 15 | Which relay: nearest, slow one left, one that does not start | in the app | the app's rules, in the library | MATCHED | in 14; the Mac on public relays (`relay-again.md`) |
| 16 | A relay lost and joined again; another of its region | | | MATCHED | cut every 0.7 s, both ways; 17 of 17 |
| 17 | A relay that goes mute without closing | goes on after 205 s | after 122 to 165 s | MATCHED, and quicker | all four, one run each |
| 18 | The relay by IPv4 or IPv6 | both tried at once | IPv4, then IPv6 | MATCHED, a second or two later where IPv4 is dead | READ: no IPv6 on this machine |
| 19 | Relay by WebSocket | only by a switch for tests | none | MATCHED: never used in the app | READ `derphttp_client.go:354` |

### Direct paths

| # | | Go, as the app has it | Blood | | Seen |
|---|---|---|---|---|---|
| 20 | Two homes behind routers that keep a port | direct at once | direct at once | MATCHED | 0.02 to 0.03 s, all four |
| 21 | Routers that change the port; UDP blocked | the relay carries | the same | MATCHED | all four, 16 MiB |
| 22 | A port opened by hand on such a router | found | not | MISSING: STUN asks one relay | READ |
| 23 | IPv6 | yes | **no** | **MISSING** (regression 4) | READ |
| 24 | The relay ends, the direct path stays | | | MATCHED | all four, a new connection too |
| 25 | A new address in the middle of a connection | goes on after 3 to 6 s; direct again in 1 of 3 runs within 40 s | after 6.3 s; direct again in 3 of 3 | MATCHED | 3 runs each, all four |
| 26 | Told of a changed network by the system | yes | **looks every 5 s** | **DIFFERS** (regression 5). A new network with the same address is not noticed until the relay is missed | READ, and 25 |
| 27 | A packet from an address not known | tried | dropped until its ping comes | DIFFERS: not seen to matter in 20 or 25 | READ |
| 28 | Silence, then a word | | | MATCHED | 35 s of it, all four |

### The tunnel, and TCP in it

| # | | Go, as the app has it | Blood | | Seen |
|---|---|---|---|---|---|
| 29 | WireGuard with the pre-shared key; keys renewed under a held connection | | | MATCHED | 200 of 200 lines over 200 s, slowest 5 ms, all four |
| 30 | Loss, reordering, copies, small buffers | | | MATCHED | 56 of 56 networks in each pairing with Blood (Go with Go 54), both back ends |
| 31 | 3 % lost by each router | 8 Mbit/s | 54 Mbit/s | MATCHED, and quicker | 16 MiB each way, one run |
| 32 | Speed over a relay far away | 250 kB 1.69 s | 0.77 s | MATCHED here (`tcp6.md`). **On the Mac over New York 25 kB took 703 ms, Go 641** (one run each, from a build before the last change; its 250 kB 3065 and 3526): to be run again | the Mac's figures by message, not read by me |
| 33 | Speed on a clean direct path | 2.1 Gbit/s | 1.7 | DIFFERS: slower, and far above any home network | 5 runs each, middle |
| 34 | Packet size, half-closed connections, what was written before a close, `tc_drain` | | | MATCHED | in 10 |
| 35 | UDP inside the tunnel | yes | none | MISSING, not met: the app asks for TCP alone | READ, `Tailcat.swift`, `Tailcat.kt` |
| 36 | The tunnel's own post-quantum handshake (tailcat's `Hybrid`) | in the library, not to be reached through its C interface | none | MISSING, not met | READ |

### A device's day

| # | | Go, as the app has it | Blood | | Seen |
|---|---|---|---|---|---|
| 37 | The client stands still for 200 s, as in sleep | the connection never comes back, a new one of the same client neither (60 s each); a new client at once | the connection goes on after 0.7 to 1.2 s | MATCHED, and better | all four. A stopped process, **not a Mac asleep** |
| 38 | Idle for a minute, server and client | 13 ms of processor, 202 waits, 43 MB | 8 ms, 73 waits, 20 MB | MATCHED | with Python's own in it |
| 39 | Written to the output: keys, addresses | nothing at all | nothing in good order; "measuring HOST: the relay's certificate..." when one is refused | MATCHED | 0 bytes from both; no secret |
| 40 | Threads, descriptors and memory after many clients; cancelling | | | MATCHED | 2 of 2, 4 of 4 |
| 41 | **Systems: Mac (Apple's chips), iPhone, Linux; Android, Windows, Intel Mac** | all | the first three; on an iPhone it has never run | **MISSING** (regression 1). Blood compiles for Windows here up to the linker; for Android it wants the NDK | tried each: `build.sh --target` |
| 42 | Read by others; constant time; secrets left in memory | in use for years | **not checked** | **MISSING** | |

**In neither**, since the app's Go library is built without them (`build-tags.txt`) or tailcat has no such thing: a control server and login, logout, key expiry, access lists, MagicDNS and names, exit nodes (in the library, not to be reached through its C interface),
port mapping on the router (UPnP, NAT-PMP, PCP: `ts_omit_portmapper`), Tailscale's UDP relays. **The earlier reports counted port mapping as missing against Go; that was wrong for the app's build.**

## Better than Go

- A connection lives through sleep (37), a server is reachable at once after its start (5), a mute relay is left sooner (17), and a changed address finds a direct path again every time (25).
- 250 kB over a far relay in half the time, and seven times the speed at 6 % loss (31, 32).
- The relay choice is in the library, one call for all apps (15); both ends know whether they are direct (`road.md`); the reason a relay is refused can be asked for (`tc_info`).
- 2.1 MB in the program, Go 19.4 (`libtailcat.md`, 26 December).

## What changed since the first table (`plan.md`, 26 December)

Done since: the relay map and choice, which it left to the caller; the way through sleep, a mute relay and restarts, which nobody had tried; the bursts. New as gaps: the proxy, TLS 1.2, the systems. Fallen away: WebSocket and port mapping, which the app's Go does not use.
Explained: a Go client that moved and found no direct path again, once unexplained (`direct.md`), does so with Go at the other end too, in 2 of 3 runs.

## Not run

- **No public relay for this report.** The Mac has been through them with both libraries today and yesterday (`../handoff/mac/relay-again.md`).
- Two real networks; IPv6; a phone; any system but Linux; days of use. The broken copies of the whole library: last run in parts, not again.
- The equal names that hung the app were the app's local network, not tailcat (`road.md`), and are mended.

## For the Mac

With `parity.py` as it is (needs the Go library and the Blood one, each as a `.dylib`, and `tailcat-peer`): not possible there, it uses Linux's namespaces. So by hand, with the app over each library in turn (test vaults, software keys):

1. **Sleep.** Two devices linked through tailcat alone, one of them the Mac. Close the lid for 1, 5 and 30 minutes. After waking: seconds until a change on the other device appears, and whether the log shows a new connection or the old one. The clock may stand still there, which a stopped process does not show.
2. **Change of network.** While linked: Wi-Fi off and a phone's hotspot on, and back. Seconds until a change comes through, and "direct" or "relay" before and after. Then two networks that give the same address, if there are any.
3. **Local network refused.** System Settings, Privacy, Local Network: the app off. Codes and sync have to work over the relay; note what macOS asks, and when.
4. **A network with IPv6 alone** (a hotspot often is): does the Blood reach the relay at all? This is the one row (18) that could turn from slower into broken.
5. **The proxy**, if ever a company uses the Mac app: started from the Terminal with `HTTPS_PROXY` set, Go's goes through it, Blood's does not. No need to run it.
6. Row 32 again from `dc278344` or later: 25 kB and 250 kB through New York, five runs a side.

## Run again

    . /opt/net/tc/env.sh                                     # blood 0.0.23, Go offline
    H=checks/net/libtailcat; GO=.../libtailcat.so; BLOOD=.../libtailcat.so; PEER=.../tailcat-peer-tls      # README.md there
    $H/live.sh $GO $BLOOD $PEER SCRATCH with python3 $PWD/$H/parity.py $GO $BLOOD real.json many go-blood   # restart many hold mute asleep idle quiet; proxy and oldtls want $PEER at the end
    QUICK=1 $H/homes.sh $GO $BLOOD $PEER SCRATCH nat blood go    # nat hard open noudp lossy; MOVES=1, RELAY_DIES=1
