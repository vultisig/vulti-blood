# Tailcat in Blood against Go's own, round by round

Decision 94's rig, and one machine alone. `checks/net/libtailcat/climb/run.sh` and `here.sh`; the numbers are medians over Go to Go's, under 1 is better. Ours is on the pinned Blood 0.0.27.
Rig: two machines 91 ms apart there and back, the relay on a third, 12 and 86 ms from them.

| round | what was worst | cause, and how it was shown | change | after |
|---|---|---|---|---|
| 1 | here, direct, Go to ours: 1 MB 4.6 to 17.6, 16 MB 3.8 to 5.0 | up to 130 packets in a row lost at our UDP socket, whose buffer was the system's 200 KB: a trace of every segment | 7 MB asked for, as Go does (`widened`) | 1 MB 1.09 to 1.25, 16 MB 1.14 to 1.52 |
| 2 | rig, direct: 16 MB 2.38 to 2.45 | at most 1 MB under way in one connection: 1.55 s is 16 round trips. Go's most is 8 MB. By arithmetic, then by the simulator | a window that doubles while it holds the stream back, to 8 MB; all together below 256 MB dialled, 64 MB dialling; 2 s of quiet give the memory back | with round 3, below |
| 3 | rig, a steady stream: 15 to 32 times Go's bytes sent back | an acknowledgement for each second segment, where Go sends one for all that it read in one go | the same | 1.2 to 5.7 |
| 4 | one machine, direct, ours to Go's: a stream 1.92, its processor time 1.5 to 2 | a call to the system for each packet, and Go's side could take none of them in bundles: its processor time fell with ours when both were bundled | UDP_SEGMENT on Linux, as magicsock does it | 0.87, 0.7; on the rig the sender's processor time 1.43 to 0.60 to 0.89 for ours to ours |
| 5 | the ceiling of 64 MB, set for the phones' sake, made 16 MB 1.9 to 2.4 | connections whose device had vanished kept their part of it: in the simulator the twelfth transfer took 29.8 s | who is done or gone gives it back | 0.60 to 0.98 on one machine; 1.4 s |
| 6 | by relay, 100 KB from ours: 1.09 to 1.23 | 16 KB in one TLS record: the relay reads none before it has all, and a connection that begins carries 14 KB in one time there and back | 4 KB, as Go's client writes | 0.96 to 0.99 (10 rounds); 100 KB from Go to ours, down: 1.17, open |
| 7 | rig, a stream from Go to ours: 1.3 to 2.8 | two causes. A window that opened by megabytes at once was answered with 2 MB at line rate, which were lost (a trace). And Go's sender fills whatever window it is offered: 6.3 MB into our 8, 1,400 packets lost, and on from a threshold of 458 packets (its own counters, read while it ran); into its own receiver's 4 MB it does not | the window opens with what comes; 4 MB offered, and 8 only to one that is known to be ours | see below |
| 8 | a message after a rest, over 12 KB: as slow as Go's, 2 trips for 20 KB and 3 for 60 | TCP begins with 10 packets, and again after each silence, in Go's as in ours; counted in the simulator, then on the rig | 64 KB at once; near a relay 28 packets, for it holds 32 for a device; where packets were lost no more than went well | direct, 91 ms apart, 60 KB: 275 ms to 94, both ways, when ours sends. By relay 303 to 267: there the system's own TCP to the relay begins small as well |
| 9 | in the app, by a relay 100 ms there and back: 10 MB up to 9 s, 1 MB 2.2 s | two causes. The first doubling ended for good when a round trip grew by an eighth, which a flight of our own does (app-sync's probe). And repairs went out in front and all at once: Go's relay keeps 32 packets for a device and throws away the oldest, so the repairs (a trace: 205 sent again, and the gap never closed) | slow start ends as in RFC 9406; by a relay more than 10 ms away 28 packets at once after a rest, 12 on the way, the rest at twice the window a round trip, repairs too; a repair not told of after 1.25 round trips goes once more | libtailcat alone, 10 MB: 60 of 60 under 3 s, before 4 to 18 s in half of them |
| 10 | a way that became 1.8 s there and back at once: a save 15 to 19 s | the timeout took nothing for lost and began again from one packet | the first answer after a timeout says by its clock what it answers (RFC 3522, 4015): then the window is as it was and nothing goes twice. Only where both sides send their clocks | the simulator 17.1 to 0.9 s; the app 0.96 s, main 4.6 and 15.4 |
| 11 | in the app, one direction of a standing connection: 11 to 15 s for each 10 MB | a loss at a window of 64 packets set where the doubling ends, and that stayed to the connection's end (a trace) | by a relay that is forgotten after a rest, and without one the window is tried wider by a quarter a round trip | 28 of 30 under 3 s, median 1.7 |
| 12 | a code beside a 16 MB file: 372 ms in the middle, 1.6 s at worst | each file grew its window until the relay threw something away, and what came later waited behind that; and app-sync's `near` was not in that head | by a relay no more than 10 MB a second, and evenly | 91 ms in the middle, 17 of 18 at 132 or less; 10 MB 30 of 30 under 3 s, median 1.64, worst 2.97 |

Open: a long stream from Go to ours. 11 rounds of 20 s: 0.99 before the clocks and 1.17 with them, that is alike; but Go's sender has more timeouts to ours than to its own (22 to 3, then 28 to 4), and its slowest runs are slower.

The price of rounds 9 to 12: 100 KB by the relay takes 224 ms where round 8 had 208 (419 before the climb). On a way of 64 kbit a save takes 5.3 s against 5.2 over both directions, which is level. A relay that
gives more than 10 MB a second is not used to the full. All by a forwarder or a wire on one machine: on the rig's three machines rounds 9 to 12 were not run by libtailcat alone. Stall test 719 of 720 in
these rounds: one word of a Go client that ends 20 ms after it was missing once.

What was tried and did not do what it was for: TCP timestamps (kept, as Go has them; Go's timeout falls to its floor of 200 ms all the same); that a window which stands still while a piece is missing holds a lossy
stream back (mended, but the simulator shows no gain); and the first runs with loss, which lost whole bundles for one packet and said ours was up to 12 times slower.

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

## The rig, a path that loses packets

One machine between two of its own networks, 50 ms there and back, single packets lost (`lossy.sh`). 1 %, 4 to 5 rounds: every pairing 2 to 3 Mbit/s, 1 MB 1.0 to 2.7 s; ours and Go's differ less than their own rounds do.
3 %, 1 to 2 rounds: about 1 Mbit/s for all. Both use CUBIC, which takes each loss for a full path.

## The rig, direct by IPv6 alone

10 and 3 rounds. Go to Go stayed on the relay each time; every pairing with ours went direct in 92 ms, 100 KB 366 to 373 ms, 16 MB 544 to 1158. **No win over Go is claimed by it:** our test relay has no IPv6 address, which may be why Go did not.

## With no bundles on either side, as on a Mac or an iPhone

One machine, on four cores and on one: the stream's time 0.47 to 0.93, processor time for a MB 0.32 to 1.03 of Go's. It is an x86; no ARM core was measured.

## One machine, after round 1

15 rounds, ours to ours: by relay 100 KB 0.48 to 0.55, 1 MB 0.41 to 0.52, 16 MB 0.46 to 0.49; direct 100 KB 0.48 to 0.50, 1 MB 0.91 to 1.00, 16 MB 1.10 to 1.31. 16 MB that ours sends to Go, direct: 1.58.

## Everything away for a while, by tailcat's relay alone (1 January 2027)

Two whole apps, 100 ms there and back, 12 pairs at once on four cores; a login saved 3 s before the line is back; from its being back to the login on the other device.

| away | | median | worst |
|---|---|---|---|
| 45 s, before | 94 | 3.2 s | 31.9 and 33.1 s, the next 4.4 |
| 45 s, after | 252, the last 72 with all of it | 1.8 s | 2.8 s |
| 170 s, after | 20 | | 6.3 s |

The listener's connection to its relay was the one of before the cut. It was asked whether it is still there only when another connection of the same program came to the relay, that is when this side dialled; in the long runs its
last dial had ended a second before the line was back. Sync speed saw the same from outside, in the system's own counters: what the listener said stood in the queue until TCP's next try, 33 s after the one before. Now a dial that cannot
come to the relay has the listener ask as well, so the dead connection is given up while the line is still away; once the listener is at the relay again everybody without a session is dialled at once; and who says hello twice makes it ask,
with five seconds for the answer and, where none came, pauses from a minute to half an hour.

## Who goes first, where iroh's relay is slow (1 January 2027)

Iroh's public relay lets about 50 KB a second through (measured by the traveller: 7.2 MB in 143 s), tailcat's some 15 to 19 Mbit/s (3 MB in 1.6 s). All that is said stays with whichever library connects first, so tailcat has a start
before iroh. Below: whole apps, the switches as in a release build unless it says otherwise, iroh's relay held to 50 KB/s, 100 ms there and back; before is build 4458.

| | before | after |
|---|---|---|
| a vault made by two, after a scan (tailcat has up to 3 s) | not within the 100 s waited, 2 of 2 | 14.8 to 18.2 s with the computing, 6 of 6 |
| a file of 3 MB between a vault's own devices (1 s) | 0 of 3 within 9 s | 0.8 s, 3 of 3 |
| a file of 1 MB, the second device opened 0 to 13 s after the first | 3 of 10 within 14 s | 0.6 to 0.7 s, 12 of 12 |
| opened, until in step | 486 ms | 237 ms |
| the same at 300 ms there and back | 1438 ms | 1666 ms: **slower** |
| another person's device, test kind, 200 ms: a shared file of 1 MB | 22.7 s | 1.18 s |
| a change to it | 1.58 s | 0.77 s |

1.5 s instead of 1 won nothing. With tailcat's relay dead, or its packets vanishing at one side: a scan went on by iroh 5 of 5, some 2 to 4 s later; own devices 9 of 9 as before; another person's device is met 1 s later, once.
Over the public relays (the traveller, release kind, 3 rounds): a login 0.09 s, a code 0.07, 3 MB 0.83, all direct; with UDP blocked at one side 0.13, 0.08, 1.64, by tailcat's relay.

## A line so narrow that an answer waits for seconds (1 January 2027)

Two whole apps in the test kind, by tailcat's relay alone, 64 kbit/s and 200 ms (`checks/windows/bad_net.py`, `crawl`): an unlock, three logins changed, and the last one saved 8 s before that side locks.

| | before | after |
|---|---|---|
| rounds in which the last login came | 3 of 6 | 12 of 12 |
| a green round, all of it | 28 to 35 s | 21 to 26 s |
| of what was sent, twice | 272 of 1,622 KB | 0 of 1,608 KB |

When a connection of ours comes to the relay the others ask it whether it is still there, and gave it 1.5 s (a trace: asked 0.86 s after the unlock, given up at 2.36; in another, 47 KB said by then and 13 of them still in the line). The answer stood behind
what had been said before the question, so a connection that worked was made anew, and all that had stood in it went again. Now the relay has as much longer as what was said before takes at 64 kbit/s, 8 s at most, and only if something
came from it since it was asked. Where nothing comes it is 1.5 s as before, which is what finds a dead connection after an outage: 45 s away by the relay, 144 of 144 came, median 1.8 s, the longest 3.6 and then 2.8.

With a release build's switches two devices alone never met it (12 of 12 rounds, none given up): there no second way is dialled. But a third device of the vault that is off is dialled again and again, and each dial comes to the relay.
The same rounds with such a one, release switches: before, 33 connections given up and 3 of 10 rounds without the last login; after, 1, and 12 of 12, 22 to 31 s (a good one before: 30 to 34).

Tried and left out: a way counted as late by what it took of late (branch `slow-line`) halved what went twice, and without the above nothing was won in the rounds; with it, it adds nothing. And a window that stops growing once half a second
of its own stands in the line (branch `full-line`, not pushed): 7 of 8 rounds, no quicker.

## The tunnel's new keys on a narrow line

The tunnel asks for new keys every two minutes, and the answer has to be there within five seconds. By a relay our receiving side offered four seconds of what comes in, and never
less than 64 KB, which is eight seconds of an 8 KB/s line: the answer stood behind it. Now it offers three seconds, and once a stream has gone on for two seconds no less than
16 KB. Nothing else is changed: what goes directly, and a word now and then, are as they were.

Two apps on one machine, a wire of 8 KB/s and 200 ms to and fro, by a relay, seconds until the whole list is there; 1b158a855 and the same with this:

| | before | with it |
|---|---|---|
| 1,000 passwords | 235.0, 235.3 | 232.5, 232.2 |
| 500 passwords | 119.8 | 119.9 |
| 1,000, from a sender without any of the slow-line work | 266.8, 250.2 | 248.6, 232.2, 239.4 |

Files, median of six in ms: by a relay 1 MB at 100 ms 712 and 740, at 300 ms 1800 and 1809; 16 MB 2273 and 2254, 3614 and 3629. Directly 1 MB 690 and 670, 1788 and 1781; 16 MB
1263 and 1275, 3264 and 3301. The test kind: 1,000 in 232.6, nothing sent twice.

The change of keys itself, counted in the relay's frames, 1,400 passwords in some 325 s, two changes in each run, one run of each:

| | asked for new keys, before | with it |
|---|---|---|
| a sender without the slow-line work | 11 times in 47 s, then 6 in 21 s | 2 times, then once |
| both sides with it | once, once; answered in 1.1 and 0.9 s | once, once; in 1.3 and 0.9 s |

So it helps where the other side is an older one. With both sides new the sender holds back by itself, and the keys were in time before too.

A long way, 500 passwords at 8 KB/s, seconds: at 1 s to and fro 130.7 and 130.1, at 1.5 s 142.7 and 143.2, at 2 s 166.6 and 167.6. At 2.5 and 4 s the two apps did not meet in nine
minutes, before or with it. In the simulator, TCP alone, it costs up to a tenth there (4 s: 102 s and 112 s), and 6 % at 1 Mbit/s and 1.2 s: the window comes back up only where a
round trip is under three seconds.

Few runs of each: they show that nothing gets slower where the apps work at all, not how much is won.

Open, and older than this: no link at 2.5 s to and fro and more; and in the simulator at more than a second to and fro a connection stays at some 64 KB for each round trip, whichever
side knows of the relay (1 Mbit/s and 1.2 s: 219 s for what the line carries in 90). Why was not looked for. At 0.6 s it is 110 s.
