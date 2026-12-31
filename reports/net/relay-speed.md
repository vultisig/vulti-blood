# The relay's speed

What the owner saw on 2026-12-31: an ask by the relay came to the phone only after a long wait. All figures here: Linux, one machine, our own copy of the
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
**this machine has no IPv6, so that is not tested**. A Blood program tells the address by IPv6 that STUN names, Go all the machine has (`parity-2.md`, row 23).

## 4. What an open connection carries

Relay alone, Go and Blood in all four pairings, `BULK=N ... dialtime`, medians of 7. The same in every pairing to 1 %, but for one: 100 KB to a Blood client from Go
at 40 and 100 ms took 248 and 608 ms, the others 330 and 811.

| round trip to the relay | 100 B and an answer | ten writes of 100 B at once and an answer | 100 KB |
|---|---|---|---|
| 40 ms | 83 ms | 83 ms | 330 ms |
| 100 ms | 203 ms | 203 ms | 811 ms |
| 200 ms | 403 ms | 403 ms | 1610 ms |

So neither a delayed acknowledgement nor Nagle's rule is seen. 1 MB and 16 MB: one run each at 100 ms, too few to be a result.

| 100 ms | 1 MB up, down | 16 MB up, down |
|---|---|---|
| Go to Go | 5.1, 5.5 s | 85, 87 s |
| Blood dials Go | 0.8, 4.3 s | 3.3, 35 s |
| Go dials Blood | 3.8, 1.0 s | 29, 3.3 s |

The slow ones are those that Go sends.

## Not measured yet

1 (start) but for the server's start on Linux; the large sizes with enough runs, and Blood to Blood; anything against the released iroh; an address whose relay has
changed; IPv6; a run between two devices.

**For the owner, no change made:** a phone whose app wakes without being told of it (`woke`) stays out of reach for up to 2 minutes, as with Tailscale's own.
