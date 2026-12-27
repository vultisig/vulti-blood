# The library with the log kept as bytes, on the Mac (queue entry 87)

2026-12-27, 20:00 to 00:33 +04, Apple M5 Max (18 cores), macOS 26.6. 10,000 made-up logins, the vault file of `speed-mac-4`.
**Branch** = `vulti-wip/packed-log` `ede56c9a`, no patch, built from a local clone into a new folder: fork compiler 0.0.23 (`#a6b7e1c4`), 331 functions, 9,261,968 bytes, sha256 `83e56c868695190b...`.
**Main** = `d01d1af4`, the commit the branch leaves main at: the program of `speed-mac-5`, measured again tonight in turns with the branch. It gives `speed-mac-4`'s figures again.

## Outcome

- **Memory: the branch is below the Rust in all four columns.** At rest 109 MB (Rust 122, main 139), after a save's reconcile 162 (180, 214), locked 160 (180, 212), peak of the first reconcile 155 (193, 212).
- **`EntryIndex.init` and `entryIndex` of a save's new list are now faster than the Rust:** 0.80 and 0.65 of its time; main 1.05 and 1.15.
- **First reconcile and a save: as on main,** 0.04 and 0.32 (main 0.35) of the Rust's time.
- **It does cost time in three calls, though the branch's note says no call on the log is slower:** `VaultLog.fromBytes` 4.7 ms (main 3.3), `VaultLog.toBytes` 4.6 (4.0), the end of a session 1.29 (1.13). All three stay under the Rust. Beside a save of 100 ms this is small.
- **What the Mac shows follows what the allocator holds, not what is in use.** With its cache of large blocks off it follows what is in use.

## Memory at 10,000 logins

MB of footprint more than with the slot's bytes read; a process for each, median of three runs (within 2.5 MB of each other).

| | Rust | Main | **Branch** | `speed-mac-4`: Rust / main |
|---|--:|--:|--:|--:|
| the log read | 64 | 45 | **23** | 64 / 45 |
| the most within the first reconcile | 193 | 212 | **155** | 194 / 212 |
| **at rest: the list and its index** | 122 | 139 | **109** | 122 / 139 |
| **after a save's reconcile** | 180 | 214 | **162** | 179 / 214 |
| **locked** | 180 | 212 | **160** | 179 / 212 |
| the most at any time | 193 | 215 | **164** | |
| the log and the vault ended too | 35 | 44 | **30** | 35 / 44 |

### In use, or held?

All zones, MB less the start (30.0 in use, 44.9 held), one run each:

| | Rust: in use / held / footprint | Main | Branch |
|---|--:|--:|--:|
| at rest | 56 / 166 / 122 | 81 / 212 / 139 | **63 / 160 / 109** |
| after a save's reconcile | 71 / 197 / 180 | 92 / 227 / 214 | **63 / 168 / 162** |
| locked | 34 / 164 / 180 | 59 / 204 / 212 | **42 / 156 / 160** |

- **After a reconcile and when locked the footprint is about what is held.** Locking frees 21 MB on the branch and the footprint falls by 1.5. At rest it lies between the two: part of what is held has not been touched yet.
- With `MallocLargeCache=0` it follows what is in use. At rest, after the reconcile, locked: Rust 62 / 77 / 42, main 84 / 84 / 64, branch **57 / 58 / 37**.
- In use, the branch is below the Rust after a reconcile (63 against 71), but still above it at rest (63 against 56) and locked (42 against 34).
- 17 MB of Blood's "in use" are the pool threads' arenas (`speed-mac-5`). With `BLOOD_THREADS=1` the branch has 46 / 46 / 25 in use (main 63 / 75 / 42) and a footprint of 106 / 158 / 157: then it is below the Rust everywhere.
- Linux says 82 MB in use at rest for the branch against 112 on main, a quarter less; here 63 against 81, also about a quarter less.

## Times at 10,000 logins

ms, median of five runs of the whole table for the branch, and three of its rows of 10,000 for main.

| Call | Rust | Main | **Branch** | Main / Rust | **Branch / Rust** | `speed-mac-4`, main / Rust |
|---|--:|--:|--:|--:|--:|--:|
| **unlock and the first reconcile** | 3,967 | 166 | **161** | 0.04 | **0.04** | 0.04 |
| reconcile again, nothing new | 123 | 48.0 | 43.1 | 0.40 | 0.36 | 0.38 |
| reconcile with one login changed | 129 | 52.6 | 48.0 | 0.41 | 0.36 | 0.40 |
| **one save, all of the core's part** | 322 | 102 | **103** | 0.35 | **0.32** | 0.35 |
| **`entryIndex` of the new list** | 8.8 | 9.6 | **5.7** | 1.15 | **0.65** | 1.16 |
| **`EntryIndex.init`** | 14.7 | 14.0 | **11.9** | 1.05 | **0.80** | 1.07 |
| `VaultLog.fromBytes` | 4.9 | 3.3 | **4.7** | 0.69 | **0.96** | 0.68 |
| `VaultLog.toBytes` | 11.9 | 4.0 | 4.6 | 0.33 | 0.36 | 0.34 |
| lock: the end of the session | 1.68 | 1.13 | 1.29 | 0.66 | 0.75 | 0.65 |

The Rust's column is from the branch's runs; each ratio is taken within its own run. The Mac was busier than for `speed-mac-4`, so the ratios say more than the times.
At 1,000 logins `VaultLog.fromBytes` goes from 0.67 (`speed-mac-3`) to 1.00, `EntryIndex.init` from 0.95 to 0.77.

### Rows over 1.05 of the Rust (89 rows)

None is about the log or the list any more. 80 of 89 rows are at or under 1.00, 7 between 1.00 and 1.05.

| Row | Branch / Rust, five runs | Main |
|---|---|--:|
| `newLogin` (1.6 µs) | 1.23, 1.23, 1.24, 1.23, 1.24 | 1.22 tonight |
| `HiddenPicture.hide`, 1024 x 1024 (2.8 s) | 1.09, 1.10, 1.10, 1.13, 1.23 | 1.08 tonight, 1.10 |

`EntryIndex.init` and `entryIndex` of the new list have left this table. `EmergencyKey.fromPicture` stands at the line: 1.05, 1.05, 1.00, 1.09, 1.14 (main 1.07 tonight, 1.08). The branch does not touch these three.

## How sure

- **Memory: sure.** Three runs agree, main and the Rust repeat `speed-mac-4` to within 2 MB. It is not a timing, so it was run without waiting for a quiet Mac.
- **The ratios: sure. The times in ms: less so.** The two quiet minutes and the low load could not be had for most of the evening: the Mac was in use and others were building (load up to 160).
  Branch: two runs began under a load of 4 and ended at about 4, with somebody at the Mac; the other three ended at 10 to 17. Main: two at about 3, one ended at 38. `speed-new-*` and `speed-old-*` give each run's load, idle time and rows.
- In the five branch runs the ratio of `EntryIndex.init` is 0.78 to 0.81, of `entryIndex` 0.61 to 0.65, of `fromBytes` 0.93 to 0.97. Main's run that ended at 38 is off in several rows (a save 0.49); its other two are not.

## Not run

The branch inside the app; its answers against the Rust's (the differential cases); a `--clang` library; memory at 1,000 logins. Nothing needs the owner. macOS asked nothing.

`speed-mac-6/`: all runs, medians, memory and zones, scripts, build logs, `mem-mac.diff` (the measuring program reads macOS's figures in place of Linux's `/proc`; the library is not touched). SCRATCH, DEV and HOME stand for local paths.
