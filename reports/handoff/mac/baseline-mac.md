# The Swift app's figures, and ours beside them (queue entries 60, 72(a), 66's bundle size)

2026-12-27, 16:02 to 17:10 +04, Apple M5 Max, macOS 26.6. Load 1.3 to 3.9 before each run; nobody touched the Mac for the two minutes before any timed run, nor during it.
**Swift:** the test build of `baseline-times.md` ("Vulti Baseline", app source `3f6bfc16`, Release), built again with three steps added (a login opened, one saved, memory). Its own bundle id, test folder, software keys, sandboxed. Its window was in view and never active.
**Blood:** main `782f032a`, toolkit `d07d9792`, fork 0.0.23 (`#a6b7e1c4`), release. Main has moved since (`e1ff7a76`, which also changes `mac/blood-ffi`); that was not measured.

**Not like for like: the Swift figures include a real window. Ours are `compare.sh`'s `walk`: layout and drawing lists, but no window and no graphics card.** A difference of a few milliseconds means nothing here.

## Outcome

- **Unlock at 10,000 logins: our list holds all of them 0.32 s after the other device's answer. The Swift app takes 5.1 s.** At 1,000: 0.13 s against 0.67.
- **Disk: 18.1 MB against 57.8, but ours lacks AutoFill.** With it about 24 MB (an estimate from Linux).
- **We lose on memory with a large vault. The list at rest with 10,000 logins: ours 504 MB, without a window; the Swift app 313 MB, with one.** At 1,000 we hold less (82 against 132).
- **Most of that is not in use.** It is freed blocks that macOS's allocator keeps. With that cache off (`MallocLargeCache=0`, one run each) ours holds 97 MB and the Swift app 138.
- **A save is no faster than the Swift app's:** 0.83 s against 0.82 to 0.86 at 10,000, about 0.3 s each at 1,000. (Linux had 3.0 s; the save's mends are not in this build.)
- **We also lose** on the work left after a login is opened (0.70 s against 0.22 at 10,000; the page itself is ready in 2 ms) and on the two helper programs (355 and 338 kB against 96 and 76).

## Times, ms

Median of five runs. *Drawn*: the first drawing that shows it. *Settled*: Swift, the last main-thread work of 8 ms or more; ours, nothing left to do on any thread, so ours counts more.

| Step | Swift 1,000: drawn / settled | Blood 1,000: drawn / settled | Swift 10,000: drawn / settled | Blood 10,000: drawn / settled |
|---|--:|--:|--:|--:|
| start to the first window, at the window server | 147 | not measured here (1) | 143 | not measured here (1) |
| start to the home screen | 185 | 10, no window | 180 | 10, no window |
| unlock 1: name entered to code | 48 | 0.1 / 6.6 | 268 | 0.1 / 36 |
| **unlock 2: answer to the list with all logins** | **672** / 1,112 | **125** / 1,208 (2) | **5,148** / 5,579 | **318** / 2,689 (2) |
| open one letter | 68 / 68 | 0.7 / 1.1 | 664 / 1,766 | 0.7 / 1.1 |
| a search's first letter to the list | 99 / 111 | 0.4 / 0.6 | 146 / 147 | 0.8 / 0.9 |
| "amber" / "mail" typed (drawn) | 60 / 65 | 0.2 / 0.3 | 94 / 109 | 0.4 / 0.9 |
| every row (All) | 3,043 / 3,072 | 0.9 / 1.1 | not run: minutes | 1.3 / 1.5 |
| **opening a login** | 192 / **192** | 0.5 / **270** | 217 / **217** | 2.0 / **696** |
| **saving a new login** | **229** / 321 | 0.5 / **309** (3) | **824** / 857 | 0.4 / **826** (3) |
| lock | 59 | 1.2 / 96 | 90 | 0.9 / 227 |

1. From entry 69's report (`ui/system-mac-7.md`): our real app orders its window to the front at 127.8 ms; the toolkit's probe is seen at the window server at 145.5 and 147.9. So about equal. Our window makes itself the active one, so it was not started here.
2. *Drawn* is from a second run of five (`shown.sh`) that waits until the list holds all N logins. *Settled* is `compare.sh`'s; the second run gave 1,160 and 2,614. What runs until then was not looked into.
3. Our *drawn* is only the form closing. When the new row stands in the list was not timed; 309 and 826 are the most it can be. The Swift app's *drawn* is the row in the list.

In the Swift app a save is timed from the call its form makes, not from a click. "Password copied" was left out there: it would use the general clipboard.

## Memory, MB (footprint, what Activity Monitor shows)

Median of three runs.

| | Swift 1,000 | Blood 1,000, no window | Swift 10,000 | Blood 10,000, no window |
|---|--:|--:|--:|--:|
| at rest, locked, after the start | 42 | 8 | 43 | 9 |
| **list open, at rest** | **132** | **82** | **313** | **504** |
| typing in search, 10 s | 152, most 154 | 82 (4) | 344, most 346 | 504 (4) |
| after one save | 151 | 87 | 713 | 585 |
| a code ticking for a minute | 132 (106 to 143) | not measured (5) | 678 (430 to 741) | not measured (5) |
| locked again | 141 after 2 s, 121 after 30 s | 83 (56 to 87) | 482, then 464 | 436 (36 to 460) |
| the most ever | 342 | 87 | 918 | 585 |

4. After four searches, not while typing.
5. Entry 69 measured the real app in its window with a small test vault: 367 to 448 MB with a code on the page, 89 MB on the list, 63 MB locked. **There we lose clearly:** the Swift app holds 106 to 143 with 1,000 logins. The cause is known (it draws each second).

The Swift app uses 5.8 to 6.3 s of processor time for a minute with a code on the page.

**The same at 10,000 with `MallocLargeCache=0`, one run each:** list at rest, Swift 138, ours 97; after a save 143 and 97; locked 91 (74 after 30 s) and 23. Price for ours, three runs: a save 852 ms instead of 826, the unlock 2,843 instead of 2,689.
This is a diagnosis, not a proposal yet: how a shipped app would switch the cache off was not looked into. More on it in `speed-mac-4.md`.

## Disk, bytes

| Part | Swift app, `strip -x` (`baseline-sizes.md`) | Blood, `bundle.sh --screens` (it strips) |
|---|--:|--:|
| **Whole bundle** | **57,768,072** | **18,056,480, without AutoFill** |
| the program | 44,261,656 | 15,552,416 (15,624,597 before `strip -x`) |
| `vulti-mcp` / `vulti-native-host` | 96,040 / 76,400 | **355,040 / 338,160** |
| frameworks | none | none |
| AutoFill extension | 11,143,870 | not built: it needs a profile. Linux: 4,483,672 for its program, and 1,277,839 of translations |
| Safari extension | 341,273 | 218,196 (the test extension) |
| resources | 1,844,932 | 1,578,256: translations 1,277,839, browser extension 260,894, icon 36,204, `core.json`. `Assets.car` (263,000) is not in ours |
| **a vault's folder**, 1,000 / 10,000 logins | 8,835,479 / 82,545,872 | 8,865,643 / 83,344,492 |

- Both apps: arm64 only. The Swift app's size as built was measured again and is the same as before, 77,776,280. Its stripped figures are the earlier ones.
- The vault's folder is the same in both: at 10,000 the sealed slot 40.8 MB, the log once more 30.6 MB, the locked store 10.6 MB.
- Our bundle is signed for this Mac only (`--sign -`). It was not started or registered.

## Commands

    # Swift: baseline-mac/baseline-time.diff is what was added to baseline-time/ (a scratch copy)
    baseline-time/build.sh DEV/Vulti/worktrees/mac/baseline-time OUT;  LIMIT=120 baseline-time/run.sh OUT prepare
    RUNS=5 SIZES=1000 LIMIT=60 run.sh OUT app;  RUNS=5 SIZES=10000 LIMIT=90 run.sh OUT app               # times
    MODES=mem RUNS=3 SIZES="1000 10000" LIMIT=240 run.sh OUT app                                        # memory
    # Blood
    UI_REV=d07d9792 blood/ui_app/workspace.sh WS;  blood build app.main --release -o vulti-ui
    sh blood/ui_app/compare.sh vulti-ui NEW;  python3 reports/handoff/mac/baseline-time/summary.py NEW/results.tsv
    baseline-mac/shown.sh;  baseline-mac/uimem.sh vulti-ui x                                             # unlock 2 drawn; memory
    find APP -type f -exec stat -f '%z %N' {} + | sort -rn                                              # sizes, and the vault's folder

## Not run, and what needs the owner

- **Cannot be measured by script:** the unlock with Touch ID, the keychain and the Secure Enclave, in either app. The test builds use software keys.
- Not run: our app's memory in a window with 1,000 or 10,000 logins (somebody has to work it by hand); our start here (note 1); the first start after a restart of the Mac; `--lto full`; rows 4 to 6 of `shell.md` section 11; All at 10,000 in the Swift app.
- **The owner:** the memory of our real bundle with a large test vault, unlocked with Touch ID; the start after a restart.

`baseline-mac/`: `swift-table.md` and `blood-table.md` (every row, all runs), raw results, scripts. DEV, SCRATCH and HOME stand for local paths.
