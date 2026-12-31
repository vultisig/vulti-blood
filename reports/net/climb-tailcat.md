# Tailcat in Blood against Go's own, round by round

Decision 94's rig, and one machine alone. `checks/net/libtailcat/climb/run.sh` and `here.sh`; the numbers are medians over Go to Go's, under 1 is better. Ours is on the pinned Blood 0.0.27.
Rig: two machines 91 ms apart there and back, the relay on a third, 12 and 86 ms from them.

| round | what was worst | cause, and how it was shown | change | after |
|---|---|---|---|---|
| 1 | here, direct, Go to ours: 1 MB 4.6 to 17.6, 16 MB 3.8 to 5.0 | up to 130 packets in a row lost at our UDP socket, whose buffer was the system's 200 KB: a trace of every segment | 7 MB asked for, as Go does (`widened`) | 1 MB 1.09 to 1.25, 16 MB 1.14 to 1.52 |
| 2 | rig, direct: 16 MB 2.38 to 2.45 | at most 1 MB under way in one connection: 1.55 s is 16 round trips. Go's most is 8 MB. By arithmetic, then by the simulator | a window that doubles while it holds the stream back, to 8 MB; all together below 256 MB dialled, 64 MB dialling; 2 s of quiet give the memory back | with round 3, below |
| 3 | rig, a steady stream: 15 to 32 times Go's bytes sent back | an acknowledgement for each second segment, where Go sends one for all that it read in one go | the same | 1.2 to 5.7 |

An acknowledgement that waits for no clock came before the first round: `relay-speed.md`.

## The rig, first table

By relay, 20 rounds: dial 0.99 to 1.00 (Go 472 ms), first byte 0.99 to 1.00 (569), an ask 0.99 to 1.00 (97).

Direct by IPv4, 8 rounds, ms:

| | Go to Go | Go to ours | ours to Go | ours to ours |
|---|---|---|---|---|
| dial | 462 | 1.01 | 0.99 | 1.00 |
| first byte | 554 | 1.00 | 0.99 | 1.00 |
| direct after | 92 | 1.00 | 1.00 | 0.99 |
| 100 KB up, down | 367, 367 | 1.00, 1.00 | 0.99, 0.99 | 0.99, 0.99 |
| 1 MB up, down | 378, 374 | 0.98, 1.04 | 1.02, 0.99 | 1.02, 1.04 |
| 16 MB up, down | 650, 1156 | 2.45, 1.31 | 2.38, 1.78 | 2.38, 1.32 |

## The rig, direct by IPv4, after rounds 2 and 3

6 rounds; the stream over 20 s, two rounds, both given.

| | Go to Go | Go to ours | ours to Go | ours to ours |
|---|---|---|---|---|
| dial, ms | 476 | 1.01 | 0.99 | 0.96 |
| first byte, ms | 568 | 1.01 | 0.99 | 0.96 |
| direct after, ms | 92 | 1.00 | 1.00 | 1.00 |
| 100 KB up, down, ms | 371, 370 | 0.99, 0.99 | 0.99, 0.99 | 0.99, 0.99 |
| 1 MB up, down, ms | 384, 383 | 0.99, 1.02 | 1.02, 0.97 | 1.01, 1.01 |
| 16 MB up, down, ms (worst) | 696 (754), 1178 (1271) | 0.87 (1307), 0.55 (663) | 0.94 (719), 0.99 (2997) | 0.77 (547), 0.46 (544) |
| stream up, Mbit/s | 267, 267 | 229, 128 | 343, 332 | 692, 683 |
| stream down, Mbit/s | 261, 193 | 346, 342 | 229, 171 | 691, 510 |
| sender's processor for a MB, up | 6.3, 6.6 ms | 1.29, 4.32 | 1.43, 1.57 | 1.43, 1.34 |
| taker's processor for a MB, up | 12.6, 13.0 ms | 0.55, 0.96 | 1.25, 1.31 | 0.63, 0.63 |
| memory at the end, dialling, dialled, MB | 46, 100 | | | 0.69, 0.65 |

Up is from the one that dials. Still above 1: **Go sends a long stream to ours slower than to its own** (1.13 to 2.09), and the processor time of ours when it sends. In the worst of these runs Go spent 4 times its own
processor time and sent no more bytes than usual, so it was not loss; my guess, not shown yet, is the number of acknowledgements it has to work through: its own taker reads up to 64 packets as one from the system
(UDP GRO) and answers once for them, ours reads them one by one. By relay: the run was longer than the rig's ten minutes and gave nothing; to be split.

## One machine, after round 1

15 rounds, ours to ours: by relay 100 KB 0.48 to 0.55, 1 MB 0.41 to 0.52, 16 MB 0.46 to 0.49; direct 100 KB 0.48 to 0.50, 1 MB 0.91 to 1.00, 16 MB 1.10 to 1.31. 16 MB that ours sends to Go, direct: 1.58.
