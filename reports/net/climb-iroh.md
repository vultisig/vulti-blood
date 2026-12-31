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
