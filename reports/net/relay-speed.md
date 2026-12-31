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

## Not measured yet

1 (start), 3 (relay to direct), 4 (small messages, 100 KB, 1 MB, 16 MB) against Go; anything against the released iroh; an address whose relay has changed;
a run between two devices.
