# The full speed table, three runs (queue entry 47)

2026-12-27, 10:27 to 10:40 +04, Apple M5 Max, macOS 26.6. Library from main `e670a325`, unmended, fork compiler `0.0.23 (#a6b7e1c4)`: 330 functions,
9,157,664 bytes, sha256 `68d51f15b171ece5...`, the same library as entry 38's. Rust at `3f6bfc16`. The 1-minute load was 2.28, 2.07 and 1.85 at the start of the three runs.

## Outcome

- **76 of 86 rows are at or under 1.00**, the same 76 in each run. 6 more are at or under 1.05. **4 are over 1.05.**
- **The rebuild of the quick store is mended here too:** at 10,000 logins **0.74** (was 2.48) and, with a memo of all, **0.54** (was 1.77).
- **`key_operations` at 10,000 logins: 0.72 to 0.74**, the cloud has 0.78 to 0.81.
- **`loginsCsv` is over 1.05 for the first time: 1.23** (1.05 in entry 27's one run). The other three were on that list before.

## Every row over 1.05

µs, the median of three runs.

| Row | Rust | Blood | **Blood / Rust** | Three runs | Entry 27, one run |
|---|--:|--:|--:|---|--:|
| `Vault.fromBytes` | 1.27 | 2.46 | **1.93** | 2.00, 1.93, 1.93 | 1.92 |
| `loginsCsv`, 1,000 logins | 749 | 923 | **1.23** | 1.25, 1.23, 1.23 | 1.05 |
| `HiddenPicture.hide`, 1024 x 1024 | 2,295,639 | 2,523,121 | **1.10** | 1.10, 1.10, 1.10 | 1.10 |
| `EmergencyKey.fromPicture` | 121,372 | 131,609 | **1.08** | 1.09, 1.08, 1.08 | 1.08 |

Over 1.00 but not 1.05: `emergencyGalleryPicture` 1.04, `planPasswordImport` 1.03, "mail" typed at 1,000 logins 1.03, `VaultLog.fingerprint` at 10,000 1.02,
`EntryIndex.init` at 10,000 1.02, `sealEmergencyKey` 1.01. Counted by the ratio as the table prints it: `VaultLog.fingerprint` at 1,000 logins, 1.00 there (41.14 µs against 40.99), is among the 76.

`loginsCsv`: Blood took 775 µs in entry 27 and 888 to 940 now, the Rust 739 and 710 to 766. Why was not looked into.

## The quick store

| Row | Rust, ms | Blood, ms | **Blood / Rust** | Three runs | Before, main `b878bedd` |
|---|--:|--:|--:|---|--:|
| `QuickStore.rebuildWith`, no memo yet, 10,000 | 263.6 | 195.9 | **0.74** | 0.74, 0.74, 0.75 | 2.48 |
| a memo of all, 10,000 | 262.1 | 142.5 | **0.54** | 0.54, 0.54, 0.55 | 1.78 |
| no memo yet, 1,000 | 25.7 | 18.2 | **0.71** | 0.71, 0.70, 0.71 | 0.88 |
| a memo of all, 1,000 | 25.4 | 13.1 | **0.52** | 0.52, 0.51, 0.52 | 0.64 |

**The full table has no row for `key_operations`.** The cloud's 0.60 and 0.78 to 0.81 come from another program, `harness-quick`'s `bench` (`reports/crypto/quick-rebuild.md`), so that was
run too, three times (load 2.0, 1.7, 1.6):

| Row of `harness-quick` | Rust, ms | Blood, ms | **Mac** | Cloud, built-in | Cloud, clang |
|---|--:|--:|---|---|---|
| `key_operations`, 10,000 | 11.1 | 8.1 | **0.74, 0.73, 0.72** | 0.77, 0.78 | 0.82, 0.80 |
| `key_operations`, 100 | 0.084 | 0.062 | **0.73, 0.73, 0.73** | 0.64, 0.64 | 0.66, 0.66 |
| `rebuild`, 10,000 | 1,118 | 520 | **0.46, 0.47, 0.47** | 0.61, 0.60 | 0.60, 0.60 |

- The Mac's 0.74 and the cloud's 0.60 for a rebuild are of two programs: like with like it is 0.47 here against 0.60.
- The bench was built with the fork 0.0.23; the cloud's figures are of 0.0.22. Its `build-blood.sh` asks for 0.0.22 and puts `~/.blood/bin` first in the path, so it started that compiler once, which refused; its build
  line was then run by hand with the fork. Nothing in `~/.blood` was changed by me.
- Over 1.05 in that bench: `shared_item` 1.29 to 1.35, the software key's `generate` (0.04 µs) and `from_bytes` 1.22 to 1.32, as in the cloud.

## Not run

A `--clang` library. The app itself: these are the core's calls alone. Any look into `loginsCsv`.

`speed-mac-3/`: the three tables, `medians.txt` (all 86 rows), `quick-bench.txt`, scripts. Local paths are replaced.
