# The traveller: two whole apps over the real internet

Decision 97's proof. Two Linux test builds of the whole app, one test vault with 1,001 made-up logins, on rented machines in two countries (91 ms there and back), each behind a home
router of its own, over relays of our own in a third place. Driver: `checks/net/two/far.py` (its head says how); raw results stay on the rig, this page has all of them in short.
31 December 2026 and 1 January 2027. Times are seconds, **middle / worst**, from a press on one machine to the sight on the other; the two clocks are compared before each part.

**In short, for build 4443**
- A saved login is on the other device in 0.3 to 0.45 s, a code in 0.07 s, a 10 MB file in 1.5 to 1.8 s. A file under way does not hold a code back.
- In 23 travels of four builds and two branches (2,990 logins), and one with the app carried to another machine (78), **nothing was lost and nothing came twice**.
- **What is not good yet:** with both libraries on, a relay that falls silent or a new address still silences the app for 15 to 52 s. Two branches mend most of it: see "Before landing".

## At rest

| a/b, then d/e | tailcat 4438 | tailcat 4443 | iroh 4438 | iroh 4443 | both 4438 | both 4443 |
|---|---|---|---|---|---|---|
| a login, saved to seen | 0.85 / 1.77 · 0.79 / 1.04 | 0.30 / 0.43 · 0.29 / 0.30 | 0.96 / 1.58 · 0.79 / 0.96 | 0.42 / 0.52 · 0.42 / 0.51 | 0.86 / 2.39 · 0.83 / 0.98 | 0.45 / 0.62 · 0.41 / 0.57 |
| a code, asked to shown | 0.14 / 4.36 · 0.12 / 0.16 | 0.07 / 0.07 · 0.06 / 0.08 | 0.14 / 0.44 · 0.16 / 0.54 | 0.07 / 0.07 · 0.07 / 0.11 | 0.15 / 0.95 · 0.13 / 0.14 | 0.07 / 0.08 · 0.07 / 0.09 |
| a file of 1 MB | 4.58 / 6.13 · 3.08 / 5.22 | 0.78 / 0.96 · 0.76 / 0.81 | 3.01 / 4.99 · 3.78 / 6.23 | 0.94 / 1.06 · 0.85 / 0.99 | – | 0.92 / 1.07 · 0.92 / 1.09 |
| a file of 10 MB | 8.58 / 12.6 · 11.7 / 19.2 | 1.72 / 4.68 · 1.77 / 2.45 | 9.40 / 11.1 · 9.82 / 12.0 | 1.50 / 1.84 · 1.44 / 1.69 | – | 1.45 / 1.70 · 1.46 / 1.71 |
| a code beside a 10 MB file | 0.30 / 0.31 · 0.30 / 0.31 | 0.32 / 0.42 · 0.34 / 0.43 | – | 0.34 / 0.55 · 0.37 / 0.41 | – | 0.34 / 0.43 · 0.35 / 0.38 |

Ten saves and codes, six files, four codes beside a file for each cell, on each pair.
**4438's saves and codes were measured with the apps' folders on the rented disks**, where one fsync takes up to a second after a copy and a save has several; 4443's in memory. So its worst
values there, the 4.36 s too, may be the disk's, and how much of the gain is the build's is not known until 4438 has run again in memory. All files above are in memory for both.
4441 is between: files of 10 MB 2.7 and 5.0 by tailcat (on disk), 1.5 and 1.5 by iroh.
4437, opened with others' changes waiting, until all is there: 1 behind 2.3 and 3.6, 100 behind 4.0 and 4.1. 4443's are not measured yet.

## One device travels

A login is saved every 2 s for 260 s while one device moves. The table has the longest that a login took that was saved in that step: what the other person waits. A step "for 30 s" holds its own
30 s where nothing can come. 4443: a moved, b moved, a moved with b saving. 4438: one travel, a moved.

| | tailcat 4438 | tailcat 4443 | iroh 4438 | iroh 4443 | both 4438 | both 4443 |
|---|---|---|---|---|---|---|
| another address, in another country | 4.1 | 2.7, 6.5, 2.9 | 15.4 | 14.9, 17.7, 22.8 | 15.3 | 14.9, 17.4, 16.2 |
| UDP blocked | 11.0 | 9.8, 12.1, 10.4 | 2.9 | 0.5, 0.9, 0.6 | 2.1 | 0.6, 1.0, 0.5 |
| the relay cut, for 30 s | 2.0 | 0.6, 0.5, 0.5 | 54 | 52, 35, 35 | 53 | 52, 40, 34 |
| no network, for 30 s | 38 | 38, 32, 38 | 124 | 66, 35, 35 | 35 | 64, 65, 39 |
| home again | 4.0 | 3.0, 5.6, 3.2 | 64 | 6.3, 19.1, 23.1 | 6.6 | 3.6, 5.2, 5.9 |

- With both on, 4443 follows iroh: tailcat's way is whole when the relay is cut, and is not taken.
- By iroh, how long the silence lasts after the network is back depends on which device was cut: with a cut 94 s in 4438 and 4441, 36 and 5 s in 4443; with b cut 5 s in 4443, and 7 s in 4438 on one machine in rehearsal. In the logs a dial has no
  answer and the next begins a round later.
- The app shut, its folder carried to a machine in another country, gone on there, and home again (4437, tailcat, one round): 78 of 78; what was saved while it was shut was there when it opened,
  but for what was on its way in that moment: 1.5 and 2.9 s. 4443's are not measured yet.

## Before landing

| Seconds until news comes again | 4443, iroh | climb-iroh 1741e734, iroh, 4 travels | 4443, both | ways-app 7d15d8e0, both, 3 travels |
|---|---|---|---|---|
| another address | 15 to 23 | 1.8, 3.1, 2.6, 2.7 | 15 to 17 | 1.4, 4.9, 5.1 |
| UDP blocked | 0.5 to 0.9 | 0.5 to 1.0 | 0.5 to 1.0 | 1.3, 2.5, 3.0 |
| the relay cut | 35 to 52 | as long as it is cut | 34 to 52 | **0.3, 0.3, 0.3** |
| the relay back | 22, 5, 5 | 1.9, 4.8, 5.2, 7.1 | 22, 10, 4 | 0.3, 0.3, 0.3 |
| the network back | 36, 5, 5 | 1.8, 8.3, 7.0, 6.0 | 34, 35, 14 | 35, 10.4, 4.4 |
| home again | 6, 19, 23 | 2.2, 2.8, 2.2, 2.1 | 4 to 6 | 4.8, 4.4, 5.6 |

The 35 s of ways-app: one side had let the link go in the silence, the other dialled for it every 3.7 s, and each time both ways opened and closed at once, until it gave up 27 s later.
Neither branch is in a build yet, and climb-iroh has not been run with both on.

## What this does not say

- Two Linux apps on rented machines: no phone, no Mac, no real mobile network or Wi-Fi, no sleep. Another address is made by a tunnel and a router, and nothing tells the app of it, as a phone's system would.
- Our own relays, one of each kind, near one of the two. Over the relays people get: not run yet (ten saves and ten codes each are next, and will be kept apart).
- One or three travels are few: a single number of the travels can be chance.
- The walk waits as the window does, but for the display's beat (up to 17 ms) and the drawing itself.

## Measured wrongly, and set aside

Kept on the rig as `invalid.jsonl`. A relay of a stopped run held the port: no iroh relay, so iroh and both of 4438 on a/b were void. A travel that ended before the link was back. One where the script
did not press a Save that was grey for over 1.4 s, and the other device waited for it. The driver refuses or waits in each of these cases now.
