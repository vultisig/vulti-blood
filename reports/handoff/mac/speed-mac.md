# Why search is slower on the Mac (queue entry 27)

2026-12-27, Apple M5 Max, macOS 26.6. Library from main `b878bedd`, fork compiler `0.0.23 (#a6b7e1c4)`, the one entry 13 used. `mac/differential/speed.sh`, Rust at `3f6bfc16`. The 1-minute load was 2.0 to 3.5 at the start of every timing run of main and of the patch.

- **Neither 0.44 nor 2.** At 10,000 logins, Blood / Rust in the core alone: "mail" **1.13**, "a" **1.44** (1.09 to 1.53), "amber" **0.27**.
- **So both explanations hold, in unequal parts.** For "mail" the app showed Blood 0.38 ms behind (0.72 against 0.34). The core call accounts for 0.04 ms of that. The other 0.34 ms is outside it, which points to Swift reading the answer. That is a subtraction across two core versions, not a measurement of the Swift.
- **The core is also slower here than it should be.** From the Linux machine to this Mac the Rust's "mail" went from 781 to 288 µs, Blood's from 332 to 325. Two places in the arm64 code explain most of it (below).
- **`quick-rebuild.patch` is not in main, and it makes the rebuild faster than the Rust:** 10,000 logins in 197 ms with it, 658 without, Rust 264.
- **10 of 74 rows are over 1.05.** With the patch, the two rebuild rows leave that list.

## Words typed

µs, median of three runs, the runs' range of the ratio in the last column.

| Row | Rust | Blood | Blood / Rust | Three runs |
|---|--:|--:|--:|---|
| "a" typed, 1,000 logins | 24.12 | 35.42 | **1.46** | 1.46 to 1.49 |
| "mail" typed, 1,000 | 18.92 | 27.96 | **1.48** | 1.48 to 1.48 |
| "amber" typed, 1,000 | 11.42 | 5.50 | 0.48 | 0.47 to 0.48 |
| "a" typed, 10,000 | 332.75 | 508.38 | **1.44** | 1.09 to 1.53 |
| "mail" typed, 10,000 | 287.50 | 325.12 | **1.13** | 1.13 to 1.13 |
| "amber" typed, 10,000 | 150.33 | 40.04 | 0.27 | 0.26 to 0.27 |

- The spread of "a" at 10,000 is mostly the Rust's: it took either about 332 or about 470 µs, from run to run. Blood took 476 to 512. Why was not looked into.
- **It is not one back end.** The same library built with `--clang`, three runs (load not held or recorded): "mail" 1.08 to 1.09, "a" 1.04 to 1.51, "amber" 0.27 to 0.28.

## Where Blood's time goes

Samples of the timed call alone at 10,000 logins, from a scratch copy of the speed program that repeats one row for one side (`speed-mac/prof.rs.diff`). `sample` for the functions, Instruments' Time Profiler for the addresses. Own time:

| "mail" typed | | "a" typed | |
|---|--:|---|--:|
| **Blood**, 325 µs a call | | **Blood**, 492 µs | |
| `std.bytes.find` | 43% | `Pieces.find` | 59% |
| `Pieces.find` | 29% | `Index.view` | 16% |
| `Index.view` | 18% | `std.text.find_sub_in` | 9% |
| `Index.search` | 4% | `std.find_byte_one` | 5% |
| **Rust**, 264 µs | | **Rust**, 324 µs | |
| `StrSearcher.next_match` | 48% | `Index.view` | 44% |
| `Index.view` | 28% | `StrSearcher.next_match` | 40% |
| `StrSearcher.new` | 15% | the filter in `Index.view` | 8% |

1. **The bisection in `Pieces.find`** (`mac/blood-ffi/list.blood`): about 300 µs of "a", 95 of "mail". After each hit it looks for the row that the hit is in, among all the rows still to come: about 13 steps, each waiting for the one before. With "a" nearly every row hits, so the row is nearly always the next one or close to it. "amber" has few hits and does not pay this.
2. **A hit in `std.bytes.find`**, in the fork's standard library: about 27% of "mail", 88 µs. The search goes 128 bytes a step. When a step has a hit, the arm64 code moves the comparison's lanes one byte at a time through ordinary registers; the function has 248 such instructions (`umov.b`, `mov.b`). "a" is one byte long and does not go this way.

Either one is larger than the 38 µs by which "mail" is behind. A comment in `std/bytes/ops.blood` names the same trouble ("wide-mask scalarization on NEON") and says that `find_byte` avoids it. Nothing was mended or tried. The x86 code was not looked at, so why Linux does not show this is not proven.

## The store's rebuild

`git apply --check` on a scratch copy of main succeeds forwards and fails with `-R`: the patch is not applied yet. A second library was built from a scratch copy with it (330 functions, main has 329). ms, median of three runs, the range in brackets.

| Row | Rust | Main | Main / Rust | With the patch | Patch / Rust |
|---|--:|--:|--:|--:|--:|
| no memo yet, 10,000 logins | 264 to 265 | 658 (656 to 663) | **2.48** | **197** (196 to 197) | 0.75 |
| a memo of all, 10,000 | 261 to 263 | 468 (466 to 470) | **1.78** | **142** (142 to 143) | 0.54 |
| no memo yet, 1,000 | 25.5 to 25.8 | 22.5 | 0.88 | 18.2 | 0.71 |
| a memo of all, 1,000 | 25.3 to 25.7 | 16.3 | 0.64 | 13.1 | 0.52 |

- The app's earlier figure was 1,064 ms against 843 (1.26), and 984 last night. Those include the device's key and the app's side, which these rows leave out. **The gap is larger here (about 390 ms) than in the app (141 to 221), and that is not explained.** The gain in the app must be timed there.
- Only the speed was measured. The patch's answers were not compared with the Rust's here.

## Every row over 1.05

One run of all 74 rows, load 2.6.

| Row | Rust, µs | Blood, µs | Blood / Rust |
|---|--:|--:|--:|
| `QuickStore.rebuildWith`, no memo yet, 10,000 logins | 269,375 | 658,212 | 2.44 |
| `Vault.fromBytes` | 1.23 | 2.37 | 1.92 |
| `QuickStore.rebuildWith`, a memo of all, 10,000 | 265,265 | 466,944 | 1.76 |
| `EntryIndex.view`, "mail" typed, 1,000 | 18.92 | 27.71 | 1.46 |
| `EntryIndex.view`, "a" typed, 1,000 | 32.96 | 40.25 | 1.22 |
| `EntryIndex.view`, "mail" typed, 10,000 | 284.96 | 322.92 | 1.13 |
| `HiddenPicture.hide` | 2,297,644 | 2,519,838 | 1.10 |
| `EntryIndex.view`, "a" typed, 10,000 | 473.04 | 508.96 | 1.08 |
| `EmergencyKey.fromPicture` | 121,381 | 130,916 | 1.08 |
| `emergencyGalleryPicture` | 82,989 | 87,963 | 1.06 |

`siteLabels`, 2.24 on the Mac before, is 0.69 now.

## Not run

- The Swift side of a search: no app was launched. This is what would confirm the 0.34 ms.
- The full table with the patch, and more than one run of the full table on main.
- Any change to the two places above.

Raw outputs, scripts and the hot code: `speed-mac/`. Local paths are written SCRATCH, DEV and HOME.
