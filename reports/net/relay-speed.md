# The relay's speed

What the owner saw on 2026-12-31: an ask by the relay came to the phone only after a long wait. All figures here: Linux, one machine, Blood 0.0.23 (the pinned 0.0.27: see "On the pinned 0.0.27"), our own copy of the
relay behind a forwarder that holds each byte back (`checks/net/libtailcat/dialtime.py`), test keys. No run went over a public relay.

## 2. The dial of a kept address

`checks/net/libtailcat/live.sh ... dialtime ROUNDS MS...`, relay alone, medians of 7. Go and Blood in all four pairings are the same to about 1 %.

| round trip to the relay | dial | the host's first word | ask on an open connection |
|---|---|---|---|
| 40 ms | 333 ms | 415 ms | 2.0 round trips |
| 100 ms | 813 ms | 1016 ms | 2.0 |
| 200 ms | 1613 ms | 2016 ms | 2.1 |

So 8 round trips for the dial, in Go as here: the protocol's, not the port's.

## 5. From the ask to a session

`checks/net/road/ask.py` (its head says how). Seconds, 100 ms round trip unless said. "Before" is link-three at 029fb6a3f. The app there says once that
somebody waits; now it has to say so in every round for as long as that is so.

| | before | now |
|---|---|---|
| ask, nothing under way | 0.81 | 0.82 |
| a second ask right after the first one's session ended | 4.51 | 0.81 |
| the session ends and somebody waits on | 60.0 | 2.82 |
| the device is off when asked, back 26 to 37 s later (12 runs; before: 3) | 26.8 to 34.8 | 0.82 to 3.82 |
| the same, asleep with dead connections, and told that it woke (12; 3) | 26.8 to 34.8 | 0.82 to 3.82 |
| back after 30 s, 40 ms / 200 ms round trip | 30.3 / 31.6 | 0.34 / 1.62 |
| the worst seen at 200 ms, of 6 | | 4.63 |

The cause: one dial for each ask, then the minute's round. The mend, in `blood/net/road/auto.blood`: while `hurry` is said, a device is dialled again 2 s after
a dial of it failed or its session ended, then 3 s after each; a new ask dials at once and has the hosts of the local network looked at again, as the released
app does (`AutoSync.swift`, `again`). 3 s and not 5: with 5 two of 20 runs took 5.8 s.

`auto` with `hurry` in every round is the caller's part (`blood/ui_app/core/auto.blood`). A caller that says it once gets one dial, as before.

Not mended: a device whose connection to its relay is dead while nobody tells it so is out of reach for 2 minutes (120.8 s measured). That is Tailscale's own
time limit for a silent relay. An app that calls `woke` is there in 1.8 s.

## 3. From the relay to a direct way

`checks/net/libtailcat/homes.sh` with `SOON`, `QUIET` or the road's own program: two homes behind routers in network namespaces, the relay 100 ms away.

| routers | Go to Go | the road before | the road now |
|---|---|---|---|
| both keep a port (most homes) | at once in 2 of 3 runs, 5 to 6 s in the third, if nobody asks; the released app asks after 1, 3 and 6 s | 5.5 to 6.0 s, 22 of 22, at 40, 100 and 200 ms | 0.25 s, 24 of 24 |
| one takes another port for each destination (many phone networks), the other lets anybody in to an open port | at once | at once | at once |
| one takes another port for each destination, the other lets in only whom it called | **none**, the relay carries | none | none |
| no UDP | not run again | not run | none |

The cause: both sides call each other at the same moment, the first pings are stopped by the other's router, and the next round is 5 s later. Go's algorithm is
the same; the released app gets over it by asking (`Tailcat.swift`, `routeChecks`), and our road did not ask. The mend: the side that dialed asks at once, then after
0.25, 1, 3 and 6 s, then every 15 s while it is on the relay (`SEEK` in `road.blood`, `Net.seek`). No new message on the wire.

A phone on cellular with a Mac at home goes direct by IPv4 only where the phone's network or the home's router allows it, with Go as with ours. By IPv6 it often would;
**this machine has no IPv6, so that is not tested**.

### The addresses that are told

A program in Blood told the other device its IPv4 addresses and, by IPv6, only the one that STUN names; Go tells all the machine has. Now it is Go's function,
`netmon.LocalAddresses`, line by line (`blood/net/libtailcat/interfaces.blood`): no loopback, no IPv6 of a link alone, none of Tailscale's, ZeroTier's or NetBird's, at most
two of one IPv6 network on an interface; IPv4 of a link and IPv6 of a site alone only if there is nothing better. A temporary address is told like any other, as Go does. This
also **takes away** two kinds of IPv4 address that ours told and Go does not: 100.64.0.0/10, which many phone networks give, and 169.254.0.0/16 beside others.

| where | how the list is read | checked |
|---|---|---|
| the C library | getifaddrs | 5000 of 5000 made-up systems tell what Go's function tells |
| a program in Blood, Linux | `/proc/net/if_inet6`, and std for IPv4, which has no interface names, so ZeroTier's IPv4 is told | the IPv6 part 5000 of 5000 |
| a program in Blood, Mac and iPhone | the kernel's table by sysctl, as Go's `net` | 5000 of 5000 tables, laid out as Go's reader expects them, read by Go's own `internal/routebsd` too. **Never run on a Mac**: `checks/net/libtailcat/ends/mac.sh OUT` compares it with getifaddrs there and prints only how many |
| Android | nothing new: `/proc/net` is closed to apps there | |

On Apple's systems the app has to provide the call: `libtailcat.Interfaces`, with `Trust.Here` in the place of `Trust.System`, or `fn ends() -> Vec<u8> { libtailcat.interfaces() }`
in its own `Trust` (`relay-speed/interfaces.patch`). Without that it stays as it was.

IPv4 and IPv6 are tried at once and the quicker one is taken, with 10 points for IPv6, as Go (`Path.better`); that was so before.

### What to ask of the devices

With the released app and then with ours, on the same two networks, phone on cellular and Mac on Wi-Fi:

1. After a session has stood for 10 s: "direct" or "relay"?
2. Has the phone's network IPv6, and has the Mac's? (Any page that shows one's address.)
3. The same with the phone on another Wi-Fi.
4. Once, on the Mac: `checks/net/libtailcat/ends/mac.sh /tmp/ends`, its one line.

"direct" with the released app and "relay" with ours is a fault of ours. "relay" with both is the networks'.

## 4. What an open connection carries

Relay alone, Go and Blood in all four pairings, `BULK=N ... dialtime`, medians of 7. The same in every pairing to 1 %, but for one: 100 KB to a Blood client from Go
at 40 and 100 ms took 248 and 608 ms, the others 330 and 811.

| round trip to the relay | 100 B and an answer | ten writes of 100 B at once and an answer | 100 KB |
|---|---|---|---|
| 40 ms | 83 ms | 83 ms | 330 ms |
| 100 ms | 203 ms | 203 ms | 811 ms |
| 200 ms | 403 ms | 403 ms | 1610 ms |

So neither a delayed acknowledgement nor Nagle's rule is seen here. Large ones, one way and until the other side has all, seconds; 1 MB medians of 7, 16 MB two runs:

| who sends, who takes | 1 MB, 40 ms | 100 ms | 200 ms | 16 MB, 100 ms |
|---|---|---|---|---|
| Blood to Blood | 0.35 | 0.83 | 1.63 | 3.3 (one run each way) |
| Blood to Go | 0.35 | 0.83 | 1.63 | 3.3 |
| Go to Blood | 2.1 | 3.8 to 4.3 | 6.0 to 8.4 | 26 to 35 |
| Go to Go | 2.1 to 2.3 | 5.5 to 5.7 | 9.3 to 10.9 | 85 to 92 |

What Go sends is slow, whoever takes it: from a device with the released app nothing here can change that. 

**An acknowledgement no longer waits.** Ours went out with the second full segment, or 40 ms later; gVisor's after each batch it reads (`connect.go`, "Send an ACK for all processed packets if
needed"). After a loss or a stall Go's window is one or a few segments, and what is behind them waits for our word. That made ten small writes take 445 ms and not 203, four times, after
16 MB. Worse, a client that ends itself within those 40 ms never sends the rest, and the server waits for ever. `live.sh ... stalled COUNT WAIT_MS` makes it happen: the relay stands still
for a second, then five short words, the end of the connection, and WAIT_MS later the end of the client.

| Go's client, the end 20 ms later | all five came |
|---|---|
| to Go's server | 200 of 200 |
| to ours, before | 31 of 40, 69 of 80 |
| to ours, now | 160 of 160 |

With 5 ms the client itself is too quick for both: 70 of 80 with Go's server, 68 of 80 with ours. The first 100 KB from Go to a Blood client take 3 or 4 round trips by chance, as between two
of Go's; 4 may come more often than before (medians of 12 at 40 ms: 290 ms, before 248; Go to Go 329).

**A connection reset before it was accepted** is handed out with what it brought, as gVisor's; ours was thrown away with it. By a test on the stack alone; no run between two devices showed it.

## 1. A server that has just begun

`START=1 ... dialtime`: a Go client dials as soon as the server's start has returned, and again a second later; medians of 7. The road's own start (reading what is kept, the relay
map, the roots of the system) is not in it.

| round trip to the relay | Go serves: first dial, a second later | Blood serves |
|---|---|---|
| 40 ms | 4251, 334 ms | 335, 334 ms |
| 100 ms | 4610, 812 ms | 813, 813 ms |
| 200 ms | 6211, 1614 ms | 1614, 1613 ms |

## The released iroh

`checks/net/iroh/app/released_time.py`: the released app's own `crates/vulti-net` (iroh 1.7.0), built offline from its lock file, its relay taken from the environment; by relay alone. The relay is the project's
own release file, `iroh-relay-v1.7.0-x86_64-unknown-linux-musl.tar.gz` from GitHub, SHA-256 `5bae9cb4a5cc08a727d2dc8cb1572908daf1311db60daff863b60cb021f53704`: a test tool, nothing of it
ships. Loopback, test keys. Medians, ms, of 7 (200 ms: 5). Ours beside it is tailcat, from above, on 0.0.27 where it was run there.

| | 40 ms | 100 ms | 200 ms | ours, 100 ms |
|---|---|---|---|---|
| dial by a node that stands; and the host's first word | 85; 175 | 205; 424 | 405; 840 | 810; 1013 |
| dial by a node just begun; and the host's first word | 213; 312 | 511; 755 | 1013; 1496 | the same as above |
| 100 B and an answer | 82 | 204 | 405 | 203 |
| 100 KB up, down | 369, 380 | 912, 928 | 1784, 1829 | 810, 810 |
| 1 MB up, down | 454, 454 | 1101, 1105 | 2222, 2227 | 830, 830 |
| dialled as it starts | 1086 | 1206 | 3405 | 813 |
| dialled while off, back 4 s later, from its coming back | 2085 | 2204 | 2404 | not measured alike |

**iroh's dial is two and a half times quicker to the first word**: an iroh node stays connected to its relay, and a tailcat client connects to the relay anew for each dial, Go's as ours. That is tailcat's
way and not our port's. Ours is quicker in the rest.

## On the pinned 0.0.27

2026-12-31, at 1273b01fe, the compiler (`f77f9ca7…`) and std store built by `checks/ci/tools.sh`, both as pinned.

| | |
|---|---|
| tests | libtailcat 5, tailcat 38, disco 8, tcp6 73, road 17, bonjour 17, relaymap 19, tcaddr 4, derp 11, wireguard 24, tls 9, secure 14, nacl 7, nearby 6: all pass. `here` has none. For `here` and `nearby` the test command also refuses four packages' own command-line tools, as 0.0.23 refuses three; no test is among them |
| the road's 19 parts, `live.sh`, `live.sh ... six`, homes | 19 of 19 (137 checks), 60 of 60, 7 of 7, 5 of 5 |
| dial at 40, 100, 200 ms | 328, 810, 1610 ms (0.0.23: 333, 813, 1613) |
| the host's first word; an ask on an open connection | 410, 1013, 2013; 82, 203, 403 ms (415, 1016, 2016; 2.0 to 2.1 round trips) |
| from an ask to a session, 100 ms | nothing under way 0.81 s, second ask 0.81, somebody waits on 2.81, off or asleep 0.82 to 3.82 (24 runs); worst at 200 ms 4.62 |
| relay to direct | 0.25 s, 2 of 2 |
| 100 KB, 1 MB sent by ours, 100 ms | 0.81, 0.83 s |

None moved by more than 5 %, but for single asks that came a whole second earlier or later: whether the redial or the phone's return is first is chance, and the range is the same.
Speed without a delay (16 MiB there and back on loopback) scatters by a factor of two from run to run on either compiler, so it tells nothing here.

## Not measured yet

1, the road's whole start, and all of it on a Mac; an address whose relay has
changed; IPv6; a run between two devices.

**For the owner, no change made:** a phone whose app wakes without being told of it (`woke`) stays out of reach for up to 2 minutes, as with Tailscale's own.
