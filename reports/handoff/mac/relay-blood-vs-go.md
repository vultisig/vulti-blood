# Pairing through the public relay: Blood's tailcat against Go's

2026-12-26, 20:30 to 21:15. Test vaults and test keys only. One Mac, both devices on it, relay only (`TS_DEBUG_NEVER_DIRECT_UDP=1`).

## Outcome

- **The slowness was Blood's, not only the distance.** On the same relay the old library paired in 11.2 s (10.9 s in attempt 3) and Go's in 7.9 s.
- **With `b67752bb` the gap is gone:** Blood 8.5 and 7.9 s, Go 7.5 and 8.6 s.
- **Two causes, both confirmed by changing them one at a time:** Blood began sending with one packet instead of ten after a needless repeat of the first packet (SYN), and it waited for relay answers that Go does not wait for.
- **Half of the first cause is still in main.** It does not show in pairing, but transfers of 100 kB and up still grow too slowly. One condition in `tcp6/conn.blood`, `timeout` (below).
- **About 8 s is what both libraries need at this distance.** The relay is 306 ms away: this Mac is on a VPN, and the test map holds only New York, the farthest of the four relays from here. Tokyo answered a ping in 177 ms. The app itself chooses the nearest.

## In the app, public relay (tc301a.ipn.dev), ms

"Old" is the archive of attempt 3 (`c88f3e44383bd60d`); "new" is main at `ec530d78`, unmodified (`4f2d0dea1ca5e4ec`, 3,515,576 bytes).

| Run | Load | Pair: dial | connected | **both done** | Unlock: dial | connected | **open on B** |
|---|---:|---:|---:|---:|---:|---:|---:|
| Blood old, attempt 3 | 7.5 | ~3500 | 6411 | **10875** | ~3250 | 6295 | **7264** |
| Blood old | 13.4 | 3549 | 6692 | **11161** | 3587 | 6448 | **7675** |
| Go | 14.8 | 2959 | 4058 | **7960** | 2868 | 4002 | **5322** |
| Go | 10.8 | 3170 | 4088 | **7937** | 2918 | 4064 | **5141** |
| **Blood new** | 3.9 | 2877 | 4151 | **8516** | 2796 | 3811 | **4995** |
| Go | 3.8 | 2576 | 3504 | **7490** | 2653 | 4487 | **5638** |
| **Blood new** | 3.9 | 2556 | 3755 | **7878** | 2888 | 3927 | **5131** |
| Go | 3.9 | 3064 | 4275 | **8592** | 2701 | 3635 | **4729** |

One to four runs a row kind, so differences under about 1 s say nothing. The dial here is worked out from the route log line; the table below has it stamped.

### The four times asked for (new Blood, and Go)

| Run | | (a) code read to `tc_client_new` | (b) `tc_client_dial` | (c) first message there and back | (d) the app's own wait |
|---|---|---:|---:|---:|---:|
| Blood 1 | pair / unlock | 0 / 0 | 2886 / 2803 | 1265 / 1007 | 0 / 0 |
| Go 1 | pair / unlock | 0 / 0 | 2576 / 2655 | 927 / 1831 | 0 / 0 |
| Blood 2 | pair / unlock | 0 / 0 | 2558 / 2893 | 1198 / 1034 | 0 / 0 |
| Go 2 | pair / unlock | 0 / 0 | 3059 / 2705 | 1213 / 930 | 0 / 0 |

- **(a)** 21 to 30 ms more pass from the picture being given to the code being read. `tc_client_new` itself takes 0 to 4 ms.
- **(d) The app's 1 s wait costs nothing here.** It counts from the start of the dial (`HostLocator.connect`, `helloHold`), and the dial takes longer than 1 s. Attempt 3's "about 1 s of each connection is the app's own wait" is wrong for this relay; it holds only for a near one.
- **"fingerprints differ when quiet" still appears:** once in the two new Blood runs, in neither Go run beside them. It is not Blood's alone: Go had it in 2 of 5 runs at the same distance through the relay on this Mac, old Blood in 1 of 5. The link puts itself right.

## The C interface alone, old library, public relay

Five runs each, in turn, load 12 to 49. Median (lowest to highest), ms.

| Server, client | Dial | 1 kB echo | 100 kB echo: first byte | 100 kB echo: all |
|---|---:|---:|---:|---:|
| Blood, Blood | 3458 (3242–3592) | 872 (820–937) | 728 | **6999** (6522–7878) |
| Go, Go | 2854 (2659–2936) | 1045 (930–1090) | 702 | **3060** (2919–7589) |
| Go, Blood | 3334 (3177–3705) | 905 (663–1026) | 737 | **6769** (6455–7370) |
| Blood, Go | 2748 (2535–2953) | 841 (820–1049) | 631 | **3920** (3274–5700) |

- Slow whenever **Blood dials**, whoever serves. This agrees with the 4 to 12 s of `tailcat-drop-in.md`.
- Go has slow runs too: 7589 and 5188 ms. Closing takes 0 to 1 ms. The new library was not run this way on the public relay.

### Where a dial's time goes, medians in ms

Taken from the sizes and times of the encrypted records, by a small proxy in the test program.

| Phase | Blood to Blood | Go to Go |
|---|---:|---:|
| TCP connection | 98 | 88 |
| TLS handshake | 614 | 612 |
| **Joining the relay, until the first hello goes out** | **744** | **0** |
| Hello to the other device and its answer | 637 | 870 |
| WireGuard handshake | 612 | 700 |
| TCP inside the tunnel | 651 | 625 |

- One round trip to the relay is 306 ms, one to the other device about 612.
- **Not causes:** DNS (the map has addresses), the certificate check (about 0.2 s once, when the server starts, not in a dial), fetching the map or choosing the region (the app does both, before), and a second connection (as slow as the first). TLS takes the same in both.
- There is **one** fixed timer in it: the inner TCP repeats its SYN after 1 s. It is the first cause.

## The causes

**1. The first window (about 2 s of a pairing, 4 s of 100 kB).** The SYN waits in the tunnel until WireGuard's handshake is done, so its answer takes 612 + 612 ms, more than the 1 s after which it is repeated. Nothing was lost, but Blood took the repeat for a loss: it began with 1 packet, not 10, and set the limit of fast growth (`ssthresh`) to 7. Go repeats the SYN as well and begins with 10.

- The app's first message is about 9.5 kB. Old Blood sent it as 1.4, 2.7, 5.4 and 0.6 kB, a round trip each; with the change it went as one piece of 10 kB (`trace-pbl.tsv`, `trace-p12.tsv`).

**2. Waiting for the relay (0.6 to 0.7 s of each dial).** Old Blood waited for the relay's HTTP answer and key, then for its server info, before it said hello. Go reads the relay's key from the TLS certificates (DERP fast start) and sends everything at once.

## Each cause changed alone

A relay on this Mac, held back 153 ms each way so that it is as far as the public one. Scratch copies of the old source (`relay-probe/scratch-changes.diff`), five runs each, in turn. Medians, ms.

| Library | C: dial | C: 100 kB | App: connected | App: paired | App: unlock, open on B |
|---|---:|---:|---:|---:|---:|
| Blood old | 2845 | 6280 | 5354 | **8081** | 6094 |
| p1: full first window, `ssthresh` left alone | 2829 | 2523 | – | – | – |
| p12: also not waiting for the server info | 2514 | 3158 | 3147 | **5880** | 3858 |
| p123: also WireGuard's first message sent with the hello | **1882** | 2518 | 2514 | **5250** | 3307 |
| Go | 2514 | 2523 | 3154 | **5893** | 3894 |
| Blood new (main) | 2513 | **3139** | – | – | – |

- Load: C runs 23 to 49, app runs 5 to 68; new Blood 3 to 4. It hardly matters: waiting for round trips is all there is, and most rows vary by under 60 ms. Exceptions: one old Blood pairing took 9114, one Go 100 kB took 7321, and 100 kB takes either 2.5 or 3.1 s, one round trip more or less.
- This relay does not offer fast start, so here all dials are 306 ms longer than they could be, Go's too.
- The changes are for measuring only; the `blood/net` tests were not run on them.

## For the networking session

1. **Finish the window fix.** `b67752bb` changed `open` in `tcp6/input.blood`, but `timeout` in `tcp6/conn.blood` (line 322) still calls `loss` for a repeated SYN, which leaves `ssthresh` at 7 packets. What the client sent per round trip in the 100 kB test, in kB:

   | | |
   |---|---|
   | main | 13.5, 16.9, 22.4, 30.8, 31.2, 1.5 (the three runs looked at are alike) |
   | p1 | 13.5, 27.7, 55.4, 18.9, 0.7 |
   | Go | 14.9, 30.2, 49.3, 21.5, 2.4 |

   Change: call `loss` only if the phase is neither `.Dialling` nor `.Answering`. The new test in `rules_tests.blood` sees only the first flight, so it passes either way; one that looks at the second would catch it.
2. **Optional, faster than Go: send WireGuard's first message with the first hello** (`Node.poll` in `tailcat/node.blood`; p123). It saves one round trip between the devices: 0.6 s here. The relay keeps the order, so a Blood server knows the client by then. **Not tried with a Go server,** and it changes when a handshake message is sent, so it wants a review.
3. **The rest is the app's:** after "connected", pairing needs about 4 more seconds in both libraries, for its own messages going back and forth.

## Public connections

- **About 105 in all, some of that estimated.** 58 counted in the C runs; 7 app runs at about 6 each (2 servers, 2 dials, 2 measurements of the relay); 2 by `curl`; a few pings.
- **More than planned.** Go's library opens connections of its own to measure relays when UDP is off: 26 of the 58, which I had not foreseen. I stopped the first public series of app runs at three because of it, not at five a side. The last four app runs are the ones the owner asked for.

## Not measured

- Five public app runs a side; the new library's C interface on the public relay; a nearer relay (Tokyo); without the VPN; direct paths; two machines.
- The new library in the app at the held-back relay. Go to Blood was tried only on the public relay, with the old library.
- Why the fingerprints differ.

## Files and state

- `relay-probe/`: the scripts (paths point at the scratch folder), `scratch-changes.diff`, `results/`. The traces hold times and sizes only.
- The app runs are attempt 3's probe with ids of its own (`test.vulti-relayprobe.a` and `.b`); the last four have log lines added by `stamp.py`, the same for both libraries.
- **The new library built with the fork's compiler as it is** (`blood-out/all-0.0.23`); nothing had to be rebuilt.
- The app worktree is unchanged and still holds the **old** archive. The new one: `/private/tmp/claude-501/s/599319929471/scratchpad/mac3/relay/fix/rel/libtailcat.a`.
- Nothing committed. No process of mine runs, no build of mine is in Launch Services, and the probes' settings files are removed.
