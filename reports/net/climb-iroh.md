# Iroh, measured against the released app's and improved

Ours is `blood/net/iroh`; the other is the released app's library (vulti-net with iroh 1.7.0), driven by the same program over the same relay:
`checks/net/iroh/climb` (`here.sh` on one machine, `rig.sh` on the rented ones, `table.py`). Two machines, Toronto and Amsterdam, our own
iroh-relay in London, test keys. "released" is the released library by the relay alone, "released, free" the same where it may go direct.
Medians, and the worst behind the stroke.

## Where it stood (2026-12-31)

| | ours | released | released, free |
|---|---|---|---|
| start to linked, ms (20) | 528 / 545 | 863 / 881 | 862 / 898 |
| dial, ms (20) | 97 / 110 | 101 / 114 | 101 / 111 |
| first answer, ms (20) | 96 / 102 | 105 / 123 | 106 / 117 |
| 100 bytes there and back, ms (20) | 96 / 101 | 97 / 119 | 98 / 114 |
| 1 MB down, ms (20) | 227 / 447 | 244 / 478 | 228 / 439 |
| 16 MB down, up, ms (5) | 954 / 994, 782 / 1028 | 1497 / 1642, 1520 / 1842 | 1331 / 1362, 1328 / 1338 |
| 20 s without a pause, MB/s (3) | 23.1 / 18.0 | 10.6 / 10.1 | 12.6 / 12.5 |
| both ends in ONE place, the relay 86 ms away: 1000 bytes there and back, ms (20) | 173 / 183 | 173 / 179 | **0.55 / 0.91** |
| the same, 16 MB down, ms (5) | 1339 / 1630 | 2670 / 3102 | **132 / 154** |

So by relay ours is level or ahead. What it lacks is the direct way (decision 95).

## Rounds

| | what | before | after | kept |
|---|---|---|---|---|
| 1 | the sender's processor time. Half of it was one copy: each look into the app's queues copied them, 512 KB, some 90 bytes for each byte sent. `let .Some((lease, q)) = take()` copies in Blood 0.0.27 (35 us for 1 MB); taken apart after, by `move`, it does not (17 ns) | 20.8 ms per MB (released: 27.1) | 13.0; speed, start, dial and memory as they were | yes |
| 2 | many packets in one message to the relay, as the released client sends them (iroh-relay's ClientToRelayDatagramBatch, up to 16 at once); ours only read such messages before. 20 s became 12 s here, three each, medians | 22.3 MB/s; sender 11.1, receiver 21.8 ms per MB; 1.157 bytes on the wire for each | 35.3 MB/s; 4.7, 11.9; 1.045. To the released receiver 11.5 for 10.8 MB/s: there its own window is the limit | yes |
| 3 | a relay that a connection waits for is dialled every 2 s, not at pauses that grow to 16 s and more | the relay dead for 15 s: 32 s without an answer, 1.5 links used up | 17.5 s, and the link stays; four runs each | yes |

## The direct way (decision 95; off in the app until the fuzzer and the page for a cryptographer are through)

As iroh 1.7.0 has it: several paths in one connection, addresses told inside it, questions from both sides at once so that the routers let them through, the relay kept as the second path. The two machines again, each behind a router of its own that drops what
nobody asked for. Medians of 3 rounds, 6 or 9 values; "old" is the released library, dialler first.

| | ours, ours | ours, old | old, ours | old, old |
|---|---|---|---|---|
| goes direct | yes | yes | yes | yes |
| start to linked, ms | 526 | 528 | 879 | 871 |
| 100 bytes there and back, ms | 92 | 92 | 92 | 93 |
| 1 MB down, ms | 231 | 256 | 231 | 257 |
| 1 MB up, ms | 230 | 232 | 260 | 266 |
| 10 s without a pause, MB/s | 61 | 59 | 12.5 | 12.5 |
| processor of the receiver, of the sender, ms per MB | 9.7, 5.9 | 9.7, 10.9 | 20.8, 7.9 | 23.4, 15.1 |
| memory of the receiver, MB | 35 | 35 | 30 | 29 |

To an old receiver its own window is the limit. How it came there: with the system's room for a socket ours lost what came in a burst (7 MB now, as there); many datagrams go to the system in one call; and the room for what waits to be sent grew with the relay's
window instead of the path's that carried the data, so that 11 MB/s were the end.

When something breaks, the longest time without an answer in seconds (two runs each, 100 bytes over and over):

| | ours, ours | ours, old | old, ours | old, old |
|---|---|---|---|---|
| the dialler gets another address | 0.98, 1.06 | 1.10, 1.12 | 0.78, 0.81 | 1.16, 1.19 |
| nothing but the relay gets through any more | 0.52, 0.59 | 15.5, 15.6 | 15.5 | 15.7 |
| the relay dies for 15 s | 0.12 | 0.12 | | |
| no network for 30 s | 33 | 38 | 35 | 32 |

The first was 22 to 35 s at first, by a fault of ours: what one path had acknowledged was taken for another's, which then held all that came for known. The second waits, with an old app, until that one has given the dead path up after 15 seconds; ours says now that it
is dead (not measured with an old one yet).

In the app itself (Linux, both on one machine, iroh alone, its relays 50 ms away), a code asked for at the locked device's browser stands on the other device after 22 to 70 ms directly and 127 to 139 ms by the relay, six asks each.
