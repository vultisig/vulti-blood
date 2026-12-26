# TCP over IPv6 in Blood (`blood/net/tcp6`)

2026-12-26, Linux x86-64, upstream's own Blood 0.0.23 binary. An experiment: **nothing here ships, and no cryptographer has read it.** (There is no
cryptography in it but a keyed hash for sequence numbers.) RAN = seen in a run here, READ = read in source.

## Answer

- **It works with the real peer.** gVisor, set up as tailcat has it, and the Blood dial each other and move 1 and 16 MiB each way at once with equal
  SHA-256, over clean networks, 1, 5 and 20 % loss, reordering, copies, a relay that keeps 32 packets, delays of 1, 50 and 200 ms, half-close, slow and
  silent readers, and peers that echo with both windows shut. RAN: 56 of 56 networks in each direction, on each back end.
- **Faster than gVisor on one harness**: 1.6 to 2.0 GB/s against 0.2 (below).
- **Weaker than gVisor with gVisor where SACK helps**: with reordering, and at 1 % loss over a long way, up to five times slower. There is no SACK here, as asked.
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
| First window | 10 segments (RFC 6928; RFC 5681 has 3) | 10 |
| Slow start | what an ACK acknowledges, at most 8 segments (RFC 9406); 1 after a timeout | all it acknowledges |
| Congestion | NewReno (RFC 6582, "Impatient"), limited transmit (RFC 3042) | CUBIC, SACK if offered |
| Timeout | RFC 6298 with G = 200 ms, first 1 s, longest 60 s | at least 200 ms, longest 120 s |
| Given up | 5 minutes without progress (RFC 9293 3.9.1), a dial 3 minutes, an answered SYN 1 | 15 times |
| A shut window | probed with 1 byte for as long as the peer answers | the byte before, again |
| TIME-WAIT | 5 s; a later SYN may end it (RFC 1122) | 5 s |
| Least MSS believed | 88 | 88 |
| Sequence numbers, ports | RFC 6528: 4 us clock + SipHash-2-4 of both ends; RFC 6056 algorithm 3 | |
| Kept per connection | 1 MiB each way at most, 256 pieces out of order; 4096 connections, backlog 64 | 8 and 6 MiB |

**Four places that are not to the letter of the RFCs, or where they leave a choice that matters**, all needed (RAN, with broken copies that show it):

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

## Run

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

## For the owner

1. **SACK is the thing to add** if long or reordering paths matter: gVisor offers it, and NewReno mends one hole a round trip.
2. At 20 % loss and 400 ms a round trip, 2 of 1000 transfers were given up after 5 minutes: the last segment was lost some 11 times running (traced, seed 170). That is the
   60 s longest timeout of RFC 6298 and the 5 minutes, not a fault.
3. With TIME-WAIT at 5 s, as tailcat, and much loss, the side that closes last can get a reset after everything has arrived. The Blood tells that as `Closed`; gVisor tells it as a reset.
4. No keepalive is sent. A peer that vanishes while nobody writes is never noticed; WireGuard above or the app has to.
5. A buffer once grown stays until the connection is released: up to 2 MiB each. A server for many peers should set `connections` lower.
6. Two transfers against gVisor at 20 % loss take long (hours for 16 MiB) because gVisor's own timeout stays doubled; gVisor with itself is slower still.

## Not covered

- SACK, timestamps, CUBIC, ECN, urgent data (read as data), IPv4, UDP, ICMP, extension headers, fragments, path MTU: the packets are dropped, the options passed over.
- Both dialling at once against gVisor: only against segments made by hand.
- The real tailcat, WireGuard and relay beneath; macOS, iOS, Android; more than one connection sharing a congested path.
- Pacing: a window may leave in one burst, and a relay with 32 places then drops some.
- The sequence number key: SipHash has no branch or table on it (READ, upstream's source); the machine code was not read and no residue scan was done.
  `Stack.close` wipes the key; the copies in the map and on the stack are not wiped. It guards against guessing from outside the tunnel, nothing else.

## Gaps in upstream, for the fork's list

| Missing in 0.0.23 | What was done |
|---|---|
| Internet checksum (RFC 1071) | written here |
| A ring buffer of bytes (`std.VecDeque` gives no slices) | written here |
| A handle to a Blood value that C can keep, without `std.Unsafe` | the harness runs the stack as a program behind pipes |

No downloads.
