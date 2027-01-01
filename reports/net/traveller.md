# The traveller: two whole apps over the real internet

Decision 97's proof. Two Linux test builds of the whole app, one test vault with 1,001 made-up logins, on rented machines in two countries (91 ms there and back), each behind a home
router of its own, over relays of our own in a third place. Driver: `checks/net/two/far.py` (its head says how); raw results and traces stay on the rig.
31 December 2026 and 1 January 2027. Times are seconds, **middle / worst**, from a press on one machine to the sight on the other; the two clocks are compared before each part.
**Two kinds of build.** *Test kind*: switching between ways, and iroh's direct way, are on. *The release's network*: both are off, as in what people get (WAYS and IROH_DIRECT; otherwise still a test
build, for a release build has no driver). Every table names its kind. **The first table is the one to tell by**; all after it are over relays of our own, and in the test kind.

## As people have it: over the public relays

Devices in two countries, each behind a router. **4463 is the candidate, main at 6714d332f**: two rounds, middle (worst), and one round with UDP blocked on one side; nothing failed. 4461 is tailcat-own at
4666baecd, three rounds and one; 4462 is landing-57 at a1d2f86a3, one round in each kind. 26.9 is the released app's own engine, built from its tag and run without its window, one round. 1 January 2027.
Seconds, and the way that the bytes took.

| | **4463, the release's network** | the same, UDP blocked on one side | 4461, the release's network | the same, UDP blocked | 4462, the release's network | released 26.9 | 4462, test kind |
|---|---|---|---|---|---|---|---|
| a vault made on two devices, from the scan | **0.99 (1.04)** tailcat, relay and direct | 1.01 | 0.94 (0.96) | 1.06 | 1.05 | 2.0 direct and relay | 1.00 |
| the picture that opens it, 7 MB, to the other device | **4.5 (4.7)** tailcat's relay | 4.2 | 4.4 (4.6) | 4.1 | 4.4 | 3.9 direct | 4.3 tailcat's relay |
| opened by a code, from the scan | **0.79 (0.79)** tailcat's relay, and iroh's | 0.80 | 0.74 (0.79) | 0.76 | 0.79 | 0.60 direct | 0.82 |
| a login, saved to seen | **0.10 (0.10)** direct | 0.10 | 0.09 (0.09) | 0.13 | 0.09 | 0.08 direct | 0.11 direct |
| a code, asked to shown | **0.07 (0.07)** direct | 0.07 | 0.07 (0.07) | 0.08 | 0.07 | 0.06 | 0.06 direct |
| a file of 1 MB | **0.64 (0.67)** direct | 0.78 | 0.68 (0.76) | 0.90 | 0.67 | 0.84 direct | 0.64 direct |
| a file of 3 MB | **0.84 (0.87)** direct | 1.53 | 0.83 (1.10) | 1.64 | 0.82 | 0.61 direct | 0.78 direct |
| a third device added, from its scan | **0.80 (0.83)** * | 1.01 * | 0.76 (0.81) | 0.92 | 0.78 | 1.9 direct and relay | 0.75 |

\* With three machines left, 4463's third device ran beside the first on one machine, each in a home of its own; before it was in a third place. So it is in the member's table.

Before them: 4458 (landing-52 34a8e2429, the release's network, three rounds) was the same within the spread: picture 4.7 (4.8), 3 MB 0.76 (0.83), code 0.08. 4455 in the test kind: picture **142**, third device 3.4.

- With UDP blocked all goes by tailcat's relay.
- **The public relays are not alike.** Iroh's lets 50 KB a second through, flat; tailcat's carried 7 MB in 4.6 s. So a large thing on iroh's relay takes minutes, and none of the tables over our own relay shows it.
- **In the test kind the picture took minutes until 4462**, where a scanned code goes by tailcat first in every build. Before: ways-size 01f1d5433 145 and 143 s, iroh-kin-main 82e4ca99c 143 s (a third device there 1.5 s, direct). Seen in the packets of six runs: one device asks its
  home relay, the European one, for its own outer address and gets no answer for exactly 30 s; no other relay is asked, so the other device knocks at its inner address alone and no direct way comes. The US relay
  answers in 0.1 s, and 26.9 goes direct at this step. Why that relay is silent is not known; it may be this rig's place.
- **The joined head, tailcat-iroh-ask 0a418b2a5, in the test kind**, once: picture 5.1 s (all by tailcat's relay), made 1.02, opened by a code 0.78, login 0.09, code 0.07, 3 MB 0.79, third device 0.77. Iroh asks two
  relays there, and its direct way is there within 0.13 s of each link's first line. What b sends to places that never answer: iroh-kin-main 6.4 KB a second, 4462 4.6, this head 1.0; it does not stop.

- **The picture's row is the sending alone.** Before it the app makes the picture, from *Make key* on: 28 to 81 s on the rented machines (two shared virtual cores), mostly 34 to 48, in 29 runs of every build, and
  11 s on a session's machine. 26.9 took 37 s for it there, one run. It is computing, not the network. No phone was measured.

**One opened 20 s after the other**, a person's own two devices, once each way (b later | a later), the release's network.

| | **4463, 6714d332f** | 4461, 4666baecd | 4458, 34a8e2429 |
|---|---|---|---|
| what it missed is there, from its opening | 0.98 \| 1.2 | 1.0 \| 1.2 | 0.77 \| 1.2 |
| a login, saved to seen | 0.08 \| 0.09 direct | 0.08 \| 0.09 direct | 0.12 \| 0.11 iroh's relay |
| a file of 3 MB | 0.76 \| 0.86 direct | 0.88 \| 0.83 direct | **63 \| 48** iroh's relay |
| a code, asked to shown | 0.07 \| 0.07 direct | 0.07 \| 0.07 direct | not measured: it fell beside the file |

**A member**: a vault on three devices is shared once, by a code, from one of them; then that one is closed and the two others are opened. Four machines. Every build of ours with the release's network; middle
(worst) where there are more runs than one.

| | **4463, 6714d332f**, once | **member-relay f5ecd20a5**, 3 runs | tailcat-iroh-ask 0a418b2a5, once | 4462 a1d2f86a3, 2 runs | released 26.9, 3 runs |
|---|---|---|---|---|---|
| a login shared, from Share to there | 0.48 | 0.50 (0.53) | 0.50 | 0.47 (0.47) | 0.67 (0.68) |
| **a file of 3 MB shared with a member who is there** | not run: about 64 expected, as in members b6cae48ad; mended after | **1.49 (1.55)** tailcat's relay | 1.53 tailcat's relay | not run; **64** in members b6cae48ad, iroh's relay | 1.1 direct, once |
| the sharer closed, the two others opened: the member is with them after | 0.59, 3.7 | 0.80 (1.01), 3.8 (3.9) | 0.52, 3.6 | 0.82 (0.93), 3.7 (3.9) | 36 (36), 37 (37) |
| a save of the member's in the vault on an owner's device | 0.33 | 0.26 (0.31) | 0.27 | 0.35 (0.38) | not within 75 |
| a change on an owner's device, until the member has it | 0.79 | 0.17 (0.39) | 0.10 | 0.75 (0.76) | 0.13 (0.13) |
| a code asked by the member, until the owner sees the question | 0.06 | 0.07 (0.07) | 0.08 | 0.05 (0.06) | 0.01 (0.02) |

- **4463 does not hold the member's mend**, by choice: a large file to a member goes by iroh's relay at 50 KB a second in it, 3 MB in about a minute. It comes after the candidate (0a418b2a5), and a release that
  people get must hold it.
- **Why a change takes 0.79 s to the member in 4463**: a session is begun for each change, some 40 KB, and without the mend it goes by iroh's relay, which lets 50 KB a second through. Shown on one machine (100 ms there
  and back, `IROHKB=50`: our own iroh relay with that limit): a change / the member's save: 4463 0.74, 0.75 / 0.63, 0.74; 4463 with no limit at the relay 0.14 / 0.23; member-relay
  f5ecd20a5 with the limit **0.12, 0.12** / 0.32, 0.33. This is the row for the next candidate: `IROHKB=50 LOGINS=10 far.py here UI TOOLS NEW member ti`. A member's 3 MB is no such row here: it took 0.44 in both.
- The second of the two is found after nearly 4 s in each of these: the dial itself takes 0.45 s, but after it left as a locked one nothing is dialled to it for 4 s. Without the member's mend (4462) it is the same. In
  members-second d86b9c101, another tree, both were found after 1.2 s, one run.
- The file goes from the owner's device that is 86 ms from the member, in ours and in 26.9. (From the one 12 ms away 26.9 took 0.47 s.)

**An agent** in the member's place, the same steps, one run each.

| | our agent, members b6cae48ad, the owner's devices with the release's network | 26.9's agent at 26.9's engine |
|---|---|---|
| a login shared, from Share to there | 1.0 | 1.6 |
| the sharer closed, the two others opened: the agent is with them after | 0.85, 0.72 | 36.0, 36.7 |
| a save of the agent's in the vault on an owner's device | 0.27 | 1.6 |
| a code asked by the agent, until the owner sees the question; and from Share until the agent has it | 0.04; 0.04 | 0.04; at once |

## All below: over relays of our own, test kind

**4443** is main of 31 December. **The head for 4449** is ways-app 213d3c0e2: one link over both libraries, and iroh direct. 4438 and 4443 have neither switching nor iroh's direct way in them.

**In short**
- In 44 travels of four builds and six heads (5,630 logins) **nothing was lost and nothing came twice**. Nor in nine where the app was carried to another machine and home.
- At rest a saved login is on the other device in 0.3 to 0.45 s in 4443, 0.23 s in the head for 4449, a code in 0.07 s, a 10 MB file in 1.5 s with both libraries on.
- On the way: 4443 is silent for 14 to 52 s when the relay, the address or the network changes. The head for 4449 is not silent at a cut relay or blocked UDP, and for 1 to 3 s at a new address.
- **Not good yet** in that head: 3 to 5.5 s after the network is back (both on; the cause is found, a mend is written), and one 10 MB file in six by tailcat alone takes 4 to 10 s, as in 4443, and one in 30 with both on.
  Both are mended or nearly in the head after it: see below.

## At rest

a/b, then d/e where it was run. Ten saves and codes, 6 to 24 files, four codes beside a file for each. The apps' folders lie in memory: a rented disk stood still for up to a second.

| | tailcat 4438 | tailcat 4443 | iroh 4443 | both 4443 | both, for 4449 |
|---|---|---|---|---|---|
| a login, saved to seen | 0.60 / 0.79 · 0.56 / 0.67 | 0.30 / 0.43 · 0.29 / 0.30 | 0.42 / 0.52 · 0.42 / 0.51 | 0.45 / 0.62 · 0.41 / 0.57 | 0.23 / 0.25 |
| a code, asked to shown | 0.08 / 0.11 (d/e) | 0.07 / 0.07 · 0.06 / 0.08 | 0.07 / 0.07 · 0.07 / 0.11 | 0.07 / 0.08 · 0.07 / 0.09 | 0.07 / 0.11 |
| a file of 1 MB | 4.58 / 6.13 · 3.08 / 5.22 | 0.78 / 0.96 · 0.76 / 0.81 | 0.94 / 1.06 · 0.85 / 0.99 | 0.92 / 1.11 · 0.92 / 1.09 | 0.69 / 0.85 |
| a file of 10 MB | 8.58 / 12.6 · 11.7 / 19.2 | 2.93 / 9.12 · 1.77 / 2.45 | 1.50 / 1.84 · 1.44 / 1.69 | 1.45 / 1.88 · 1.46 / 1.71 | 1.51 / 3.58 |
| a code beside a 10 MB file | 0.30 / 0.31 · 0.30 / 0.31 | 0.32 / 0.42 · 0.34 / 0.43 | 0.34 / 0.55 · 0.37 / 0.41 | 0.34 / 0.43 · 0.35 / 0.38 | – |
| opened with 1 behind | – | 3.17 / 3.55 | 3.10 / 3.65 | 0.77 / 0.77 | – |
| opened with 100 behind | – | 3.35 / 3.81 | 3.44 / 3.62 | 1.29 / 1.32 | – |

- The head for 4449 by one library alone: iroh, direct, 1 MB 0.54 / 0.84, 10 MB 0.97 / 1.68; tailcat 1 MB 0.70 / 0.87, 10 MB 1.55 / 9.92. So both on does not take the faster for a large file.
- Files with both on, 4443 and the head by turns, 16 each: 10 MB even in the middle, 1 MB quicker in the head.
- **The slow files by tailcat** (captures of 32): no packet lost between the two and no pause over 0.27 s. They begin at 2 to 25 Mbit/s, where the quick ones pass 100 within a second, and rise slowly or
  not at all. Some files before them were sent with up to a fifth more packets than they need. So a loss is taken to be where there is none, and the small window stays for the next file. Networking has it.
- An earlier version of this page, and first messages, gave 4438 0.8 to 0.9 s for a save and 4 s for its slowest code: a third to a half of that was the disks.

## One device travels

A login is saved every 2 s while one device moves. The table has the longest that a login took that was saved in that step: what the other person waits; for "no network", from its return.
4443: a moved, b moved, a moved with b saving. The head: b, a (b saving), b (b saving). 4438: a moved, b moved.

| | tailcat 4443 | iroh 4443 | both 4438 | both 4443 | **both, for 4449** |
|---|---|---|---|---|---|
| another address, in another country | 2.7, 6.5, 2.9 | 14.9, 17.7, 22.8 | 15.3, 19.1 | 14.9, 17.4, 16.2 | **3.0, 1.3, 2.1** |
| UDP blocked | 9.8, 12.1, 10.4 | 0.5, 0.9, 0.6 | 2.1, 1.2 | 0.6, 1.0, 0.5 | **0.95, 0.84, 1.3** |
| the relay cut for 30 s | 0.6, 0.5, 0.5 | 52, 35, 35 | 53, 40 | 52, 40, 34 | **0.48, 0.71, 0.46** |
| no network for 30 s, from its return | 11.6, 6.0, 11.8 | 36, 5.4, 5.3 | 5.4, 35 | 34, 35, 14 | **4.3, 3.0, 5.5** |
| home again | 3.0, 5.6, 3.2 | 6.3, 19.1, 23.1 | 6.6, 5.3 | 3.6, 5.2, 5.9 | **1.7, 1.4, 1.3** |

- The head by iroh alone, one travel: nothing over 0.55 s but the network's return, 2.2 s.
- How iroh becomes direct: every way of 14, after 0.18 s in the middle and 0.27 at most.
- The return with both on: in the slowest, a way stood 1.2 s after the network, was cut 0.2 s later for the other side had let that link go, and a new link came 4 s after that.

**A code asked for 1 s after a 30 s cut**, counted from the return, two each:

| | the asking device was cut | the other one was cut |
|---|---|---|
| tailcat 4443 | 1.3, 1.8 | 18.4, 6.2 |
| tailcat, for 4449 | 1.3, 1.6 | 1.1, 1.5 |
| both, for 4449 | 1.4, 1.3 | 4.1, 3.8 |

**Carried away** (4443, eight runs by all three ways): the app is shut, its folder goes to a machine in another country, goes on there, and comes home. Every login came. What was saved while it was shut
was there when it opened, but for the one on its way in that moment: 1.1 to 4.2 s after the opening.

## After 4449: tailcat-next e01d02a12

A larger socket, a quicker rise after a loss, an old link let go at the first refusal. **Measured at the usual Linux limit** (net.core.rmem_max 212,992: a socket gets 425,984 bytes at most), and the app
without root's right to go past it. The rented machines were set to 8 MB by hand; no build before this one asked for more than the default, so their rows do not depend on it.

| | 213d3c0e2 | tailcat-next, usual limit | with 8 MB allowed |
|---|---|---|---|
| 10 MB, tailcat alone | 1.55 / 9.92 | 1.41 / 2.24, 1.26 / 1.36 | 1.22 / 1.29, 1.24 / 1.62 |
| 10 MB, both on | 1.51 / 7.15 | 1.20 / 1.52, 1.24 / 1.51 | 1.27 / 1.37 |
| 10 MB, iroh alone | 0.97 / 1.68 | 0.92 / 1.38 | – |
| a login; a code, both on | 0.23 / 0.25; 0.07 / 0.11 | 0.22 / 0.25; 0.07 / 0.09 | – |
| the network's return, both on | 4.3, 3.0, 5.5 | 2.7, 2.7 | – |
| a code after the cut, the other one cut: both on; tailcat alone | 4.1, 3.8; 1.1, 1.5 | 1.5, 3.9; **11.2**, 1.1 | – |

- The slow files were packets thrown away at the app's own socket after they had come: over eight files 960 by tailcat, 349 by iroh, 3,443 with both on in 213d; 400 to 1,000 still at the usual limit, none with 8 MB.
- The 11.2 s: the locked one sat in a dial of 9.7 s that had begun just as the network came back, and refused the other's. Networking has the trace.
- Tailcat is direct 0.28 s after a way begins, for it now waits for the app's own handshake; before, 0.06 s at most.

## What this does not say

- Two Linux apps on rented machines: no phone, no Mac, no real mobile network or Wi-Fi, no sleep. Another address is made by a tunnel and a router, and nothing tells the app of it, as a phone's system would.
- Our own relays, one of each kind, near one of the two; over the relays people get only the first table.
- One to three travels are few: a single number can be chance. A step that shows under 0.3 s right at a change may have been just before it; then the next login, 2 s later, was on time.
- The walk waits as the window does, but for the display's beat (up to 17 ms) and the drawing itself.
- Up to the head fd46af850 our iroh relay told no device its outer address, so iroh stood by its relay alone in the heads before 213d3c0e2. 4443 and older have no direct ways of iroh as far as I know.

## Measured wrongly, and set aside

Kept on the rig as `invalid.jsonl`. A relay of a stopped run held the port: no iroh relay, so iroh and both of 4438 on a/b were void. A travel that ended before the link was back. One where the script
did not press a Save that was grey for over 1.4 s, and the other device waited for it. The driver refuses or waits in each of these cases now.
