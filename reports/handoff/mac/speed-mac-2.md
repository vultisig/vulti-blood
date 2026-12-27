# Search timed again, and the library's memory searches (queue entry 38)

2026-12-27, 09:15 to 09:36 +04, Apple M5 Max, macOS 26.6. Library from main `afe18832` (holds `79b8dca7`), fork compiler
`0.0.23 (#a6b7e1c4)`, the same std store as entry 27: 330 functions, 9,157,664 bytes. Nothing on main was mended. NOT pushed.

## Outcome

- **`Pieces.find` is mended.** For "a" at 10,000 logins it takes 7% of Blood's time, was 59%: about 10 µs a call, was about 290.
- **At 10,000 logins Blood is now faster than the Rust in all three searches:** "a" 0.43 (was 1.44), "mail" 0.69 (was 1.13), "amber" 0.27 (as before).
- **One row is still a little over 1:** "mail" at 1,000 logins, 1.02 (was 1.48).
- **`residue.sh` ends with exit 0, "nothing left behind": 28 of 28** (14 programs, both back ends). Before: 26 of 28, exit 1.

## Words typed

`mac/differential/speed.sh <library> typed`, µs, median of three runs. The 1-minute load was 2.1 to 2.4 at the start of each.

| Row | Rust | Blood | **Blood / Rust** | Three runs | Entry 27 |
|---|--:|--:|--:|---|--:|
| "a", 1,000 logins | 25.17 | 14.58 | **0.58** | 0.41 to 0.59 | 1.46 |
| "mail", 1,000 | 19.08 | 19.58 | **1.02** | 1.02 to 1.03 | 1.48 |
| "amber", 1,000 | 11.96 | 5.25 | **0.44** | 0.44 to 0.47 | 0.48 |
| "a", 10,000 | 344.08 | 149.50 | **0.43** | 0.31 to 0.44 | 1.44 |
| "mail", 10,000 | 292.75 | 202.04 | **0.69** | 0.69 to 0.69 | 1.13 |
| "amber", 10,000 | 151.71 | 40.46 | **0.27** | 0.26 to 0.27 | 0.27 |

- The 0.41 and 0.31 for "a" come from one slow run of the Rust (493 µs at 10,000), as in entry 27. Blood took 149 to 152.
- By a slip of my script the program ran twice more before these three. One of those was kept (`typed-main-0.txt`) and agrees; the other was overwritten.

## Where the time goes now

`sample`, 6 s, of the timed call alone at 10,000 logins, own time.

| Blood | "a", now (142 µs a call) | "a", entry 27 (492 µs) | "mail", now (196 µs) | "mail", entry 27 (325 µs) |
|---|--:|--:|--:|--:|
| `Pieces.find` | **7%** | 59% | **4%** | 29% |
| `Index.view` | 47% | 16% | 28% | 18% |
| `std.bytes.find` | 8% | 4% | **57%** | 43% |
| `std.find_byte_one` | 11% | 5% | | |
| `Index.search` | 10% | 4% | 5% | 4% |
| `std.text.find_sub_in` | 8% | 9% | 2% | 4% |

What is left of "mail" is mostly `std.bytes.find`: about 111 µs of 196, was about 138 of 325. Entry 27 found slow arm64 code there, in the
fork's standard library. The code was not looked at again.

## residue.sh

Run as in `core-from-main.md`, from a scratch copy of main: a `cc` that gives the programs a `/proc/self/maps` on macOS, a stand-in for Python's
`cryptography`, and both libraries with `for-tests/`. 13 minutes. `residue_sharing` now passes on both back ends, with 0 hits before its first call.
My first try stopped before any search, because my scratch copy lacked the folder `vectors`; that was no fault of main.

## Not run

The other rows of the speed table, a `--clang` library's times, and the Swift side of a search.

Raw outputs and scripts: `speed-mac-2/`. SCRATCH, DEV and HOME stand for local paths.
