# TCP over IPv6 in Blood (`blood/net/tcp6`)

2026-12-26, Linux x86-64, upstream's own Blood 0.0.23 binary. An experiment: **nothing here ships, and no cryptographer has read it.** (There is no
cryptography in it but a keyed hash for sequence numbers.) RAN = seen in a run here, READ = read in source.

## Answer

- **It works with the real peer.** gVisor, set up as tailcat has it, and the Blood dial each other and move 1 and 16 MiB each way at once with equal
  SHA-256, over clean networks, 1, 5 and 20 % loss, reordering, copies, a relay that keeps 32 packets, delays of 1, 50 and 200 ms, half-close, slow and
  silent readers, and peers that echo with both windows shut. RAN: 56 of 56 networks in each direction, on each back end.
- **Faster than gVisor on one harness**: 1.6 to 2.0 GB/s against 0.2 (below).
- **SACK and CUBIC are in** (second stage, below): on relays that drop, and over long clean ways, it now takes as long as gVisor with gVisor. **Where packets change order it is still up to four times slower**, and up to twice in short transfers over long ways with some of that.
- The tests with many seeds found two faults that all the others had passed, and long transfers against the real tailcat a third; all are fixed, and kept as broken copies (below).

## What it is

| File | |
|---|---|
| `wire.blood` | packets, checksum, options, sequence arithmetic |
| `conn.blood`, `input.blood` | one connection: what goes out and when; what comes in |
| `stack.blood` | the API: connections, listeners, `receive`, `poll`, `next` |
| `ring.blood` | a buffer that grows by doubling |
| `sim.blood`, `fuzz.blood`, `tool.blood`, `seam.blood` | the virtual network, hostile input, the program and the C functions for the harness |

Upstream used: `std.crypto.SipKey` (SipHash-2-4), `std.SecureMap`, `std.sys.Random`, `std.bytes`. Upstream has no TCP, IP or Internet checksum.
`std.sim` is a network of sockets, not of packets, so it did not help.

## Chosen, where the RFCs leave it open

| | Here | gVisor as tailcat has it (READ) |
|---|---|---|
| Nagle | none: a small write goes at once | none (`TCPDelayEnabled` false) |
| Delayed ACK | every second segment, or 40 ms; out of order at once | none, `SetQuickAck(true)` |
| First window | 10 segments (RFC 6928; RFC 5681 has 3), also after a SYN that was sent again | 10, the same |
| Slow start | what an ACK acknowledges; 1 segment after a timeout. Ended by HyStart | all it acknowledges, HyStart |
| Congestion | CUBIC, SACK if both sides have it (RFC 6675), else NewReno (RFC 6582, "Impatient") with limited transmit (RFC 3042) | CUBIC, SACK if offered, RACK off |
| After a silence of one timeout | 10 segments again; who sent an ACK was not silent | the same |
| Timeout | RFC 6298 with G = 200 ms, first 1 s, longest 60 s | at least 200 ms, longest 120 s |
| Given up | 5 minutes without progress (RFC 9293 3.9.1), a dial 3 minutes, an answered SYN 1 | 15 times |
| A shut window | probed with 1 byte for as long as the peer answers | the byte before, again |
| TIME-WAIT | 5 s; a later SYN may end it (RFC 1122) | 5 s |
| Least MSS believed | 88 | 88 |
| Sequence numbers, ports | RFC 6528: 4 us clock + SipHash-2-4 of both ends; RFC 6056 algorithm 3 | |
| Kept per connection | 1 MiB each way at most, 256 pieces out of order; 4096 connections, backlog 64 | 8 and 6 MiB |

**Seven places that are not to the letter of the RFCs, or where they leave a choice that matters**, all needed (RAN, with broken copies that show it):

1. *A segment that begins exactly at the end of the window is looked at* (RFC 9293 3.10.7.4 drops it). When both sides have filled the other's
   window and something is lost, each side's ACKs begin there, and with the RFC's test they refuse each other's for ever: a transfer with 4 KiB buffers
   and 5 % loss stood still until both gave up. gVisor accepts it too and says Linux does (`header/tcp.go`, `Acceptable`).
2. *The doubled timeout ends when the peer acknowledges something new*, not only when a segment sent once was measured (RFC 6298, Karn). It then is what
   the time since the last copy gives as a first measurement, if the estimate from before is not longer. Without timestamps and with 20 % loss the timeout
   otherwise climbs to a minute and stays; a 1 MiB transfer was given up.
3. *An ACK stands at the end of the peer's window if what was sent goes further* (RFC 9293 3.10.7.4 has `SND.NXT`). After a probe of a shut window `SND.NXT` is one beyond
   it, and gVisor takes nothing there but an empty segment exactly at `RCV.NXT`. If it was waiting for that ACK before it read on, both sides waited for ever. Linux does the same
   (`tcp_acceptable_seq`; from memory, its source is not here). See "What the first runs missed".
4. *A shut window still takes the ACK of an empty segment from beyond it*, as far as this side's whole buffer. The RFC asks for a "special allowance" and does not say which.
   gVisor needs it: after a loss it sent 11 new segments into a window it had just been told was 0 (RAN, traced), and all its ACKs then stood after them. gVisor with gVisor stands
   still there until both give up.
5. *A SYN that was sent again is no loss: the first window stays ten segments, and nothing ends fast growth* (RFC 5681 section 3.1, RFC 6298 5.7), as in gVisor. The tunnel's own handshake takes longer than the second a SYN waits when the relay is 125 ms
   or more from both sides, so there a client's first connection began so, and the first exchange took twice as long (`libtailcat.md`).
6. *In slow start a window that was not used grows all the same, up to 32 segments* (RFC 2861 and Linux want half of it used; gVisor never asks, READ `reno.go:42`, `cubic.go:186`). The
   Mac found it (`../handoff/mac/relay-again.md`): after a few small messages 25 kB took two round trips where Go took one. 32 is what Tailscale's relay keeps for a client; above
   that half has to be used, as before. RAN: `far.py ... 76 app` (10 kB, five of 2 kB, 25 kB; 304 ms there and back): the 25 kB in 0.61 s before and 0.31 s now, 5 of 5 each, in all
   three pairs with Blood, Go with Go 0.31. Counting small segments as whole ones, as Linux does, was tried and is not enough.
   **Why not gVisor's rule whole:** it is, up to 32. Beyond, a window grown by small messages alone would say nothing about what the way can take.
7. *To a peer more than 10 ms away, there and back, at most 16 new segments leave in one ms.* No RFC asks for it (RFC 9002 section 7.7 does, for QUIC) and gVisor does not do it. Tailscale's relay keeps 32 packets
   for a client; a window that left at once lost what came after them, and then a round trip or more. What is sent again is not held back. A near peer is not: nothing changes there.

One way over a relay, 152 ms (304 there and back), `far.py ... 76 one`, seconds; "all" is every run, both directions:

| | 25 kB | 250 kB, middle | 250 kB, all | Relay dropped, a run |
|---|---:|---:|---|---|
| **Blood with Blood**, 32 | 0.154 | **0.770** | 0.769 to 0.775 | none in 16 |
| Go with Go, 32 | 0.154 | 1.688 | 1.684 to 3.000 | 0 to 9 |
| Blood sends to Go, 12 | 0.154 | 0.773 | 0.769 to 0.775 | |
| Go sends to Blood, 12 | 0.154 | 1.689 | 1.687 to 3.061 | |
| Blood with Blood, only 6 above, 16 | 0.154 | 1.998 | 1.996 to 1.999 | mostly 25 to 30, once 147 |
| Blood with Blood, before both, 6 | **0.461** | 1.999 | 1.694 to 2.038 | 8 to 94 |

0.77 is the floor here: 250 kB are three flights after what the window is by then. 10 MB there and back, three in one run, two runs: at 16 ms there and back 0.80 to 1.66 (Go 2.09 to 3.46, before
7.13 to 7.73); at 80 ms 2.6 to 22.6 (Go 11.5 to 18.5, before 30.0 to 36.7): once something is lost there it is as slow as Go. Loopback alone, a held-back relay; **the Mac has not run it**.

## Run

The numbers in this part are of the first stage; those of now are under "SACK and CUBIC".

`checks/net/tcp6/run.sh SCRATCH /opt/net/tailcat` and `broken.py SCRATCH`; what each part is: `checks/net/tcp6/README.md`. Each back end has a cache and
database of its own, the script stops if both give the same code, and each library is linked from a folder named after its hash. No socket is opened anywhere.

After the last change (3 and 4 above) these were run again and are right: Blood's tests (49 of 49, debug), packets, hostile segments, edges, short connections, the real clock, the 3 new networks,
the 56 networks (56 of 56 each of the three Blood-involving pairs, both back ends, seeds 1 and 2), the sweep of seeds (6000 of 6000), and the broken copies (76 of 76). All green after the change.

| What (RAN, each back end unless said) | Result |
|---|---|
| Blood's own tests, debug and release | 47 of 47 in each |
| Packets against gVisor's `header` and `checksum`, 2 seeds of 100,000 | 200,000 built byte for byte the same, 423,113 read the same, 776,887 refused by both; **0 mismatches** |
| Hostile segments, 2 seeds | 8,596,603 into connections in every state, 0 traps, 0 broken invariants, at most 245,884 bytes kept |
| 56 networks, gVisor and Blood each way of dialling (seed 1 libllvm, seed 2 clang) | 56 of 56 each way, and Blood with Blood; gVisor with gVisor 54 (two 20 %-loss cases not done in 6 virtual hours) |
| Refusal, breaking off, a peer that vanishes, 5 idle hours with gVisor's keepalive, small writes | 21 of 21 |
| 2000 short connections, 50 at once, 1 % loss, 4 pairs, 2 seeds | all right; nothing left in memory after TIME-WAIT |
| Blood with Blood, 500 seeds x 3 buffer sizes x 2 networks | 6000 of 6000 (both back ends) |
| 16 MiB each way against gVisor on its own clock, 4 runs | all right |
| Broken copies | 76 of 76 caught (`checks/net/tcp6/broken.txt`) |

All but the last-but-one run on a virtual clock, gVisor too: its clock is the harness's, and its goroutines are let run dry at each step.
Vectors: no RFC has any for TCP. One checksum was worked out by hand (Python); the rest is gVisor's word.

**What the first runs missed.** The first broken copies let 15 of 69 through (two more failed to build, for a test was being written); tests for each were
added. The two faults: the window's end (1 above), seen once in 53 networks after an unrelated change of the dice; and a small piece that had filled the window
was sent again only after twice the timeout, because the rule against silly windows held it back. That one was seen in a trace of a transfer that had
failed for bad luck alone. The sweep of many seeds came from these.

**And what all of them missed**: 3 above. Of 8 transfers of 64 MiB each way with the real tailcat, one stood still for ever; those of 1 MiB never did. It needs a peer that echoes, so that it
does not read while it cannot write, and a window shut for longer than the first probe takes. The networks here had no such peer. Now they have ("echo-both-shut"): the code from before stands still in
2 of 3 with gVisor answering and in 1 of 3 with gVisor dialling, the code of now in none.

**Speed** (RAN; other jobs were running, load 9 to 10 on 4 cores). One way, 1 GiB, both ends in one process, every packet handed on at once:

| | GB/s | |
|---|---|---|
| Blood, libllvm (3 runs) | 1.61 to 1.98 | **8 times gVisor** |
| Blood, clang (3 runs) | 1.31 to 1.38 | 6 times |
| gVisor, GOMAXPROCS 1 (2 runs) | 0.20, 0.21 | |
| gVisor, GOMAXPROCS 4 | 0.12 | |

gVisor hands segments between goroutines and its harness copies each packet twice more, so this is no measure of its best. On the wire gVisor needs fewer packets: 928 thousand against 1321, for it acknowledges less often.

Virtual seconds for some networks (seed 1; the pair's first dials):

| 1 MiB each way unless said | Blood, gVisor | gVisor, Blood | Blood, Blood | gVisor, gVisor |
|---|---|---|---|---|
| nothing lost, 50 ms, 16 MiB | 7.8 | 7.8 | 3.0 | 7.0 |
| relay of 32, 50 ms, 16 MiB | 19.4 | 24.0 | 16.8 | 10.6 |
| relay of 32, 200 ms | 27.4 | 40.2 | 13.5 | 14.2 |
| 1 % lost, 1 ms | 0.5 | 0.5 | 0.5 | 1.7 |
| 1 % lost, 200 ms | 39.8 | 45.5 | 47.9 | 16.8 |
| 5 % lost, 1 ms, 16 MiB | 77.1 | 73.4 | 38.8 | 114.4 |
| 20 % lost, 50 ms | 115.9 | 310.7 | 96.1 | 7651.7 |
| 20 % late, 10 % twice, 200 ms | 59.8 | 60.3 | 66.5 | 12.1 |

## SACK and CUBIC

Why: Tailscale's relay keeps 32 packets for a client and then drops the oldest, so every burst loses some, and NewReno mends one a round trip (`libtailcat.md`).

| File | |
|---|---|
| `sack.blood` | what came out of order is told, the latest first (RFC 2018); what is lost, what is under way, what goes next (RFC 6675) |
| `cubic.blood` | the window's curve and HyStart, after gVisor's `cubic.go` |

- **The window is gVisor's**: its own `cubic.go`, taken as it is, plays windows made at random (`checks/net/tcp6/cubic/vectors.sh`), and the Blood gives the same window and threshold after
  each of 12,000 events (6 seeds; 900 are kept as a test). RAN.
- Differences from gVisor, chosen: any ACK with news of a range counts, as RFC 6675 has it (gVisor: only one without data and with the same window); the very first segment is mended too (gVisor waits for the timeout); a peer that
  asks for what it said it had is believed in nothing more (Linux does so); segments are shorter only while there are ranges to tell (gVisor always keeps the room free); **a repair that is lost is seen**, when more than two segments from after it have come and it has not. gVisor has RACK for that, which tailcat turns off, and waits for the timeout.
- **Two faults of the first stage came out by comparing**: ACKs that came together did not all count, so the window grew by 1.4 a round trip and not 2; and at most 8 segments counted for one
  ACK, so towards gVisor, which answers a burst with one, it grew by 8 a round trip. 1 MiB each way at 200 ms: 6.0 s before, 3.6 now, gVisor 3.8.
- **A fault of my own that only the transfer through the real relay showed.** At first ranges went in ACKs without data only. In a transfer both ways the peer's next burst of data pushed all those ACKs out of the relay's queue, and the data told of
  no ranges: with nothing lost for good, up to 8 timeouts of 200 ms in 64 MiB each way, which took 2.0 to 3.7 s, against 1.1 to 1.8 before SACK. Now ranges go with data too, as in gVisor: no timeouts. All tests and all 56 networks had passed; there is a test for it now.
- Tried and left out: sending repairs in step with what arrives (RFC 6937, as Linux does). No clear gain on any network here.
- **A fault of my own that the hostile segments found**: a range that goes round the sequence numbers ended the program (integer overflow). Mended, with a test and a broken copy.

Virtual seconds (RAN, seed 1; the pair's first dials), 1 MiB each way unless said. "Before" is the first stage, where it was written down:

| | Blood, gVisor (before) | gVisor, Blood (before) | Blood, Blood (before) | gVisor, gVisor |
|---|---|---|---|---|
| nothing lost, 50 ms, 16 MiB | 6.9 (7.8) | 7.0 (7.8) | 2.4 (3.0) | 7.0 |
| nothing lost, 200 ms | 3.6 (6.0) | 3.8 (6.2) | 3.4 (5.4) | 3.8 |
| relay of 32, 50 ms, 16 MiB | 12.1 (19.4) | 12.1 (24.0) | 11.4 (16.8) | 10.6 |
| relay of 32, 200 ms | 11.7 (27.4) | 11.9 (40.2) | 8.7 (13.5) | 14.2 |
| 1 % lost, 5 % late, 200 ms | 27.2 (39.8) | 23.4 (45.5) | 31.1 (47.9) | **16.8** |
| the same, 16 MiB | 650.2 | 631.5 | 587.6 | 632.1 |
| 5 % lost, 1 ms, 16 MiB | 28.2 (77.1) | 45.0 (73.4) | 13.5 (38.8) | 114.4 |
| 20 % lost, 50 ms | **449.0** (115.9) | 151.9 (310.7) | 78.2 (96.1) | 7651.7 |
| 20 % late, 10 % twice, 200 ms | 53.8 (59.8) | 43.9 (60.3) | 44.3 (66.5) | **12.1** |

At 20 % loss a few doubled timeouts decide, and the same network gives very different times: the 449.0 was 133.7 with an earlier build of the same day.

Late packets look lost, and each such mistake costs 0.3 of the window. gVisor makes fewer of them, for with data going both ways most of its ACKs do not count for it (READ, `isDupAck`; that this is the reason was not tested). A relay does not change the order; a direct path seldom does.

RAN with the code of now, each back end: the 56 networks, 56 of 56 for each of the three pairs with Blood (gVisor with itself 54); 6000 of 6000 seeds; 200,000 packets built the
same and 423,494 read the same, now with SACK options, 0 mismatches; 8.6 million hostile segments, a third of those that meet a connection with ranges made up, 0 traps;
2000 short connections, 21 edges; 71 of 71 own tests (one back end, release). Broken copies: 127 of 127 caught, 51 of them new (`broken.txt`); the first runs let 5 of the new ones through, and tests were added or made tighter for them.

Speed (RAN, quiet machine, 1 GiB, both ends in one process, 3 runs): 1.62 to 1.67 GB/s (libllvm), 1.61 to 1.75 (clang); before SACK 1.58 to 1.91; gVisor 0.23. Through the real relay on this machine, 64 MiB each way (`speed.md`): Blood with Blood 1.0 to 1.3 s, Go with Go 4.7 to 5.9.

Through a real relay 40 ms from each side (`live.sh ... far 40 100 PAIR`, relay only, 12 transfers of 100 kB there and back a pair and back end): median 0.65 to 0.82 s for the pairs with Blood, 0.65 for Go with Go;
over a second 6 of 72 with Blood (2.3 at worst) and 3 of 24 for Go with Go (2.1). Before: up to 8.3 s. The relay drops 91 to 311 packets a run with Blood in the pair and 10 and 30 without: ours come in denser bursts.

## For the owner

1. Bursts: spread out since (6 and 7 above), 16 segments a ms. A relay whose way to the device takes less than 20 MB/s can still lose some of a large window.
2. At 20 % loss and 400 ms a round trip, 2 of 1000 transfers were given up after 5 minutes: the last segment was lost some 11 times running (traced, seed 170). That is the
   60 s longest timeout of RFC 6298 and the 5 minutes, not a fault.
3. With TIME-WAIT at 5 s, as tailcat, and much loss, the side that closes last can get a reset after everything has arrived. The Blood tells that as `Closed`; gVisor tells it as a reset.
4. No keepalive is sent. A peer that vanishes while nobody writes is never noticed; WireGuard above or the app has to.
5. A buffer once grown stays until the connection is released: up to 2 MiB each. A server for many peers should set `connections` lower.
6. Two transfers against gVisor at 20 % loss take long (hours for 16 MiB) because gVisor's own timeout stays doubled; gVisor with itself is slower still.

## Not covered

- Timestamps, RACK (off in tailcat too), telling of copies (RFC 2883), ECN, urgent data (read as data), IPv4, UDP, ICMP, extension headers, fragments, path MTU: the packets are dropped, the options passed over.
- Both dialling at once against gVisor: only against segments made by hand.
- The real tailcat, WireGuard and relay beneath; macOS, iOS, Android; more than one connection sharing a congested path.
- The sequence number key: SipHash has no branch or table on it (READ, upstream's source); the machine code was not read and no residue scan was done.
  `Stack.close` wipes the key; the copies in the map and on the stack are not wiped. It guards against guessing from outside the tunnel, nothing else.

## Gaps in upstream, for the fork's list

| Missing in 0.0.23 | What was done |
|---|---|
| Internet checksum (RFC 1071) | written here |
| A ring buffer of bytes (`std.VecDeque` gives no slices) | written here |
| A handle to a Blood value that C can keep, without `std.Unsafe` | the harness runs the stack as a program behind pipes |

No downloads.
