# Tailcat in Blood against Go's own, round by round

Decision 94's rig, and one machine alone. `checks/net/libtailcat/climb/run.sh` and `here.sh`; the numbers are medians over Go to Go's, under 1 is better. Ours is on the pinned Blood 0.0.27.
Rig: two machines 91 ms apart there and back, the relay on a third, 12 and 86 ms from them.

| round | what was worst | cause, and how it was shown | change | after |
|---|---|---|---|---|
| 1 | here, direct, Go to ours: 1 MB 4.6 to 17.6, 16 MB 3.8 to 5.0 | up to 130 packets in a row lost at our UDP socket, whose buffer was the system's 200 KB: a trace of every segment | 7 MB asked for, as Go does (`widened`) | 1 MB 1.09 to 1.25, 16 MB 1.14 to 1.52 |
| 2 | rig, direct: 16 MB 2.38 to 2.45 | at most 1 MB under way in one connection: 1.55 s is 16 round trips. Go's most is 8 MB. By arithmetic | open | |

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

## One machine, after round 1

15 rounds, ours to ours: by relay 100 KB 0.48 to 0.55, 1 MB 0.41 to 0.52, 16 MB 0.46 to 0.49; direct 100 KB 0.48 to 0.50, 1 MB 0.91 to 1.00, 16 MB 1.10 to 1.31. 16 MB that ours sends to Go, direct: 1.58.
