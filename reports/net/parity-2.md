# Go's tailcat against Blood's: what a switch would change

2026-12-27, on the networking code of main `642e5641`, Linux x86-64, for the owner's question: no regression when we switch. Go: tailcat v0.8.0 at `b9491c13`, built with the app's own tags (`scripts/build-tailcat.sh`).
RAN = run for this report, unless a date or a report is named. READ = read in the source. An experiment; no cryptographer has read any of the Blood.

## Answer

**44 rows: 30 matched, 9 differ, 5 missing.** Since the first count: the proxy (12) and IPv6 (23) went from missing to differs, the notice of a changed network (26) to matched, and rows 43 and 44 are new. Eight more things in the question are in neither: the app's Go library is built without them.

**Not ready to switch everywhere.** What a person would notice, the worst first:

| | Regression | Who meets it | What it costs them | What closes it |
|---|---|---|---|---|
| 1 | **No library for Windows, Intel Macs and Android's x86_64 and 32-bit ARM** | everyone there | no switch there at all; they keep Go | Android on arm64 is built and ran under qemu, not on a phone (`../android/size-arm64.md`); the other two have no Blood target. Windows: linking on Windows, a judge of certificates, then all of this again there. Intel Mac: upstream makes no static library for it |
| 2 | **A company's proxy: done for `HTTPS_PROXY`, not for Windows' own settings** | Windows computers with a system proxy | tailcat does not work where Go's did; the local network still does | below, "The proxy" |
| 3 | **TLS 1.3 alone: accepted by the owner, 2026-12-27** | networks whose filter opens TLS and speaks 1.2 to the inside | tailcat does not work there; the local network does. The app is told why at once (`tc_info`, `relay_error`), and every call that ran out of time ends with: "the relay, or a filter on the way to it, speaks no TLS 1.3, and nothing older is spoken here" | nothing: no TLS 1.2 is written |
| 4 | **Direct by IPv6: written, but never run on a real IPv6 network, nor with Go** | homes and phones where only IPv6 gets through directly | if it fails there: slower, over the relay, never cut off | a Mac: step 4 below, with both libraries |
| 5 | ~~A changed network is looked for every 5 s~~ **closed** | | | row 26 |
| 6 | ~~The library cannot read tailcat's relay map~~ **closed** (the owner, decision 52) | | | the app hands the map over; where none comes, the library's own copy: row 44 |

Smaller, and not seen to matter: rows 3, 8, 22, 27, 33. **Nobody has checked the Blood for constant time** (row 42; freed memory was searched, `wipes.md`): not a missing feature, but Go's has been in use for years and this has not.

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
| 11 | TLS 1.2 | yes | **no** | **DIFFERS, accepted** (regression 3) | a relay held to 1.2: Go came through, Blood says why not (`live.sh ... refused`) |
| 12 | Through a proxy: `HTTPS_PROXY`, `NO_PROXY`; on Windows also the system's settings | yes | the environment's; **not Windows' settings, nor a proxy that is itself spoken to by TLS (`https://`)** | **DIFFERS** (regression 2) | 48 of 48, all four pairings; the rules the same as Go's in 2,000,000 made cases |
| 13 | The relay's certificate: the system's roots, Let's Encrypt's beside them, a refusal told | | | MATCHED; on iOS the app judges (`ios-roots.md`), never run on a phone | 17 of 17, 3 of 3 |
| 14 | The relay map | read by the library, kept an hour | **by the app**, or the copy built in (44) | **DIFFERS**: tailcat.dev has no TLS 1.3 | 67 of 67 without the road's part, 76 of 76 with it |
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
| 23 | Direct by IPv6 | all of this machine's addresses, and STUN | the same (2026-12-31: a Blood program too, on Apple's systems once the app provides `Interfaces`: `relay-speed.md`) | **DIFFERS** until seen on a real network (regression 4) | Blood to Blood 7 of 7 on both back ends, over a **stand-in** for the kernel's IPv6, which this machine has not: `live.sh ... six`. With Go: not possible here |
| 24 | The relay ends, the direct path stays | | | MATCHED | all four, a new connection too |
| 25 | A new address in the middle of a connection | goes on after 3 to 6 s; direct again within 40 s in 1 of 6 runs, with a Go server and with a Blood one alike | after 0.0 to 0.1 s; direct again after 0.1 s, every time | MATCHED, and better | 6 runs each where Go moves |
| 26 | Told of a changed network by the system | yes, at once and then at most once a second | the same: netlink on Linux, `com.apple.system.config.network_change` on Apple's (**compiled for no Apple system yet**), or the app's word (`road.Options.changes`). Every 5 s where nobody says it, as on Android; once a minute where somebody does | MATCHED on Linux | a new address: to the relay anew after 0.01 s, Go 0.00; between two homes data flows 0.0 to 0.1 s after the change and directly after 0.1 s, Blood dialling (Go 3.1 to 3.3 s and 8.6 s) |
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
| 41 | **Systems: Mac (Apple's chips), iPhone, Linux; Android, Windows, Intel Mac** | all | the first three, on an iPhone it has never run; **Android on arm64: built unchanged, all four pairings passed under qemu on Android 12's own C library, never on a phone** | **MISSING** for the rest (regression 1): no Blood target for Android on x86_64 or 32-bit ARM; Windows compiles here up to the linker | `../android/size-arm64.md`; `build.sh --target` |
| 42 | Read by others; constant time; secrets left in memory | in use for years | read by nobody, constant time **not checked**; freed memory searched for the keys and the address: 0 places | **MISSING** but for the last | `wipes.md` |
| 43 | Certificates a person or a company added to an Android phone | trusted (`/data/misc/keychain/certs-added`, Go's `crypto/x509/root_linux.go:29`) | **not trusted**: the system's own folder alone | **DIFFERS**, stricter. Behind a company's filter that opens TLS with such a certificate the relay is refused, with the reason told | READ, both |
| 44 | A start when no relay map can be read | fails, unless it has one it read before | **starts on the nearest relay of a copy built in**, of 27 December 2026 | MATCHED, and better | 15 of 15 on both back ends: a newer map always wins, read by the library or handed over; `live.sh ... builtin` |

**In neither**, since the app's Go library is built without them (`build-tags.txt`) or tailcat has no such thing: a control server and login, logout, key expiry, access lists, MagicDNS and names, exit nodes (in the library, not to be reached through its C interface),
port mapping on the router (UPnP, NAT-PMP, PCP: `ts_omit_portmapper`), Tailscale's UDP relays. **The earlier reports counted port mapping as missing against Go; that was wrong for the app's build.**

## The proxy

**What is there** (`blood/net/libtailcat/proxy.blood`): the relay is asked for by `CONNECT`, with a password if one is given, then TLS to the relay runs inside, so the proxy sees the relay's name and nothing else. The relay's name is not looked up here; the proxy does that. Measuring the relays and reading the map go
the same way. The library reads the environment as Go does; a Blood program hands it over (`libtailcat.proxy_from_environment`, `Options.proxy`; `road.Options` too). Why it does not work can be asked for: the proxy does not answer, does not let the relay through, or is no address.

**What is not, and what it would take:**

| | Go | For the Blood |
|---|---|---|
| **Mac** | reads the environment alone, so an app started from the Finder has no proxy | nothing is lost by switching. To do better: `CFNetworkCopySystemProxySettings` and `CFNetworkCopyProxiesForURL`, two calls in the shell or in Swift, which hand over a text for `Options.proxy`. A setting by script (PAC) needs a third call that runs the company's script and answers later. About a day, and a Mac |
| **Windows** | asks WinHTTP for the relay's address (`WinHttpGetProxyForUrl`: the settings and the script both), at most 5 s, keeps the last answer; logs in as the Windows user (`Negotiate`, by SSPI) | the same three calls in C beside `tc.c`, and the login: about 200 lines and a Windows computer in a domain to try it. Only when there is a Windows app |
| **A proxy spoken to by TLS** (`https://` in `HTTPS_PROXY`) | yes | TLS in TLS: the second channel around the first. Refused now, and said so. Rare |

**Found on the way, and mended:** a relay that could not be connected to at all (no network, no such name, a proxy that says no) was tried again **without any pause** after the second time: 9,000 to 18,000 times in some seconds here, where Go tries about 20 times. That was so in every build until today, also for the app
without a network; what it cost in battery nobody measured. Now it waits as Go does, longer each time up to 5 s, and not at all when somebody calls or the network changes. The earlier checks counted connections to a relay, and there were none.

## Direct by IPv6

A second socket, this machine's IPv6 addresses by Go's rules (not those of a link alone or Tailscale's inner ones, at most two of a network, those for one network alone only if there is nothing else), and STUN by IPv6 too. The path choice had IPv6 from the start.

**Found on the way, and mended:** an IPv6 address that the other device told was taken for an IPv4 one by its last four bytes, so a small encrypted probe went to **an unrelated host**, again as long as a direct path was looked for. SEEN with the build before (`six.py`, a client without IPv6). Only with a peer that tells such
addresses, so Go's on a network with IPv6; Blood's told none. In every build since direct paths were written, the Mac's included. Readable in a probe is the sender's public disco key alone; it is sealed for the other device otherwise. That key comes from the device's own and stays the same from start to start, so such a host could tell two probes of one device.

**Not as Go:** in a Blood program (not the C library) a move from one network with IPv6 alone to another is noticed when the relay is missed, not at once: upstream's `std` tells no IPv6 addresses.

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
4. **A network with IPv6 alone** (a hotspot often is), and one that has both: does the Blood reach the relay at all, and is there a direct path by IPv6 (`tc_client_disco_ping` tells the address) between two machines, each library with each? This is the one row (18) that could turn from slower into broken.
5. **The proxy**: nothing to run on a Mac; the environment is read the same way there.
6. Row 32 again from `dc278344` or later: 25 kB and 250 kB through New York, five runs a side.

## Run again

    . /opt/net/tc/env.sh                                     # blood 0.0.23, Go offline
    H=checks/net/libtailcat; GO=.../libtailcat.so; BLOOD=.../libtailcat.so; PEER=.../tailcat-peer-tls      # README.md there
    $H/live.sh $GO $BLOOD $PEER SCRATCH with python3 $PWD/$H/parity.py $GO $BLOOD real.json many go-blood   # restart many hold mute asleep idle quiet; proxy and oldtls want $PEER at the end
    $H/live.sh $GO $BLOOD $PEER SCRATCH proxied                                                                # the proxy, all cases; VN_ROAD=... for road
    checks/net/proxy/run.sh SCRATCH TAILCAT                                                                     # its rules beside Go's
    QUICK=1 $H/homes.sh $GO $BLOOD $PEER SCRATCH nat blood go    # nat hard open noudp lossy; MOVES=1, RELAY_DIES=1
