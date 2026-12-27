# Opening a login and saving one, measured alike in both apps; compare.sh again (entries 84, 85(a))

- **Opening a login at 10,000 logins: our app is at rest after 0.39 s and 0.30 s of processor time. The Swift app after 2.99 s and 5.4 s.** At 1,000: 0.17 s and 0.07 s, against 0.39 s and 0.55 s.
- **Saving one at 10,000: 0.40 s and 0.35 s of processor time, against 2.76 s and 5.2 s.** The new row is in the list after 0.17 s, against 0.83 s.
- **`baseline-mac.md` was wrong to say that we lose on opening a login.** Its clock for the Swift app stopped at the first 0.4 s without work on the main thread. The app then goes on for about 2.8 s more.
- **`compare.sh` since this afternoon: opening, saving and the unlock's rest take about half the time, Lock a sixth.** Nothing got slower beyond the noise.

2026-12-27, 19:18 to 19:56 +04, Apple M5 Max, macOS 26.6. **Blood:** vulti-blood `cde53782` (holds dc62ca78 and ad60c0cd), toolkit `4b4cde86` (the PIN), fork 0.0.23 (`#a6b7e1c4`), release, fresh folders.
**Swift:** the test build of `baseline-mac.md`, built again with new steps in its driver (app source `3f6bfc16`, Release, software keys, its own id, a real window that was in view and never active).
Nobody touched the Mac from two minutes before the first timed run to the end of the last. Load before each run 0.75 to 3.9.

## The table

Medians of five runs, ms. "Blood" here has its jobs on two threads, as the app with its window has them (see Method).

| | Swift 1,000 | Blood 1,000 | Swift 10,000 | Blood 10,000 |
|---|--:|--:|--:|--:|
| **Open a login, first time** | | | | |
| (a) page drawn | 98 (80 to 207) | 0.8 | 229 | 2.6 |
| (b) until the main thread's last work of 8 ms or more | 286 | none | **2,985** | none |
| main thread at work, in all | 244 | 17 | 730 | 26 |
| longest single stretch on the main thread | 200 | under 8 | 205 | under 8 |
| (c) CPU, whole process, all threads | 549 | 67 | **5,380** | **297** |
| time until the process is idle | 388 | 165 | **2,985** | **386** |
| **(d) The same login opened again, about 11 s later** | | | | |
| (a) page drawn | 129 | 0.7 | 159 | 2.9 |
| (b) last main-thread work of 8 ms or more | 138 | none | 174 | none |
| main thread at work, in all | 143 | 7 | 175 | 15 |
| (c) CPU | 150 | 12 | 192 | 44 |
| time until idle | not steady (1) | 34 | 185 (1) | 54 |
| **Save a new login** | | | | |
| (a) drawn: the new row in the list | 210 | 77 | 826 | 170 |
| (a) drawn: our form has closed | | 1.8 | | 1.7 |
| (b) last main-thread work of 8 ms or more | 329 | none | **2,605** | 9 (2) |
| main thread at work, in all | 149 | 14 | 625 | 28 |
| longest single stretch on the main thread | 53 | under 8 | 181 | 9 |
| (c) CPU | 758 | 73 | **5,246** | **353** |
| time until idle | 428 | 151 | **2,759** | **396** |

1. Small work some 0.5 s later is counted in some runs and not in others: 175 to 595 at 1,000, 181 to 690 at 10,000.
2. In one of the five runs the last such stretch ended at 213 ms.

**What the Swift app does after an opening.** At 10,000 its main thread works 0 to 0.23 s, rests half a second, then has five or six more pieces of 30 to 180 ms until 3.0 s, while other threads use 1 to 2.6 cores
(`swift-after-open.txt`). By its source an opening is noted as a use, and that starts a rebuild of the quick store (`noteUsed`, `recentChanged`, `scheduleRebuild`). That this is all of the 5.4 s was not measured. The second opening does none of it.

## Method, and where the two sides still differ

- **Same for both: (b), (c), idle.** A small program beside the app (`samp.c`) reads every 0.3 ms or so, from outside: the CPU time of the whole process (`proc_pid_rusage`, all threads, ended ones too) and whether its first thread is running
  (`proc_pidinfo`). Tried on a program with known work: 100 ms and 5 ms on the first thread were read as 100.0 and 5.1, and 255 ms of CPU in all as 255.
  Idle: under 3 ms of CPU in each of the next ten 100 ms. What the process uses at rest is taken off (medians 0.0 to 0.9 ms a second).
- **(a) is each app's own clock.** Swift: the end of the main-loop turn in which the page or row is there. Ours: the first drawing list with it.
- **The large difference left: ours has no window and no graphics card.** Swift's (a), (b) and part of its CPU include real drawing; ours do not. So (a) must not be read as 100 times faster. The rest after the drawing, seconds against tenths, is
  not explained by a window.
- **`compare.sh` gives (a) and "settled" only.** It cannot give (b), (c) or (d). Its `walk` also runs every job on the first thread, which the app does not. So there are two builds, from the same commit:
  as in main (`vulti-ui`), and a scratch one whose walk uses the app's two job threads (`blood-walk-on-threads.diff`). The table shows the second. For the first opening and the save, CPU and idle agree between the two within 8 %; for the second opening within 13 %. In the first, (b) is 135 / 359 ms for opening and 133 / 386 for saving.
- Both are started by a message, not by a real click. A Swift save starts at the call its form makes; ours at the press on Save.
- Both vaults hold the same made-up logins, but each app made its own.
- At 1,000 the Swift page is drawn in either 80 to 98 or about 206 ms; this afternoon's median was 192. Not a change of the app.
- **One series was repeated:** Swift at 10,000. The load rose to 5.1 in its second run, which took 4.3 s to idle in place of 3.0. The table has the repeat; the medians of the first are within 2 % for CPU and idle of the opening and the save, and within 14 % for every other row
  (`swift-10000-disturbed.tsv`).

## compare.sh, this afternoon and now

Medians of five, ms. Afternoon: `782f032a` with toolkit d07d9792. The whole table is `baseline-mac-2/compare-table.md`.

| | 1,000: then | now | 10,000: then | now |
|---|--:|--:|--:|--:|
| start to the home screen, no window | 10 | 10 | 9.7 | 9.9 |
| unlock 1, settled | 6.6 | 6.9 | 36 | 38 |
| **unlock 2, settled** | 1,208 | **502** | 2,689 | **1,255** |
| unlock 2, drawn | 125 (3) | 120 | 318 (3) | 299 |
| **login opened, settled** | 270 | **156** | 696 | **384** |
| **a new one saved, settled** | 309 | **133** | 826 | **396** |
| **lock, settled** | 96 | **14** | 227 | **36** |
| login opened, drawn | 0.47 | 0.42 | 2.0 | 1.4 |
| a new one saved, drawn | 0.48 | 0.52 | 0.36 | 0.37 |
| lock, drawn | 1.2 | 1.2 | 1.3 | 1.2 |
| letters, search, All: each step | 0.2 to 1.1 | 0.2 to 1.1 | 0.3 to 1.5 | 0.2 to 0.9 |

3. From a separate script then (`shown.sh`), which waits until the list holds all N logins.

- **"unlock 1+2" is not the same measure any more** (1,214 to 127 and 2,726 to 338): `compare.sh` now adds the *drawn* time, then the *settled*. Do not compare the two.
- 96 commits lie between. `ad60c0cd` (one round over the slots) names the save, the unlock and Lock; the parts were not measured one by one.
- One row rose by half: "close a letter" at 1,000, 0.62 to 0.93 ms settled. At 10,000 it fell, so this is noise.

## Not run

- Our app in a real window with these vaults: somebody has to unlock it by hand.
- The Swift app's whole table again; the memory figures of `baseline-mac.md`.
- A login opened again an hour or more later.

`baseline-mac-2/`: `open-save-table.md` (every run, all three kinds), `compare-table.md`, raw results, the sampler and scripts, the two diffs, `load.txt`.
