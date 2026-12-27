# `quick`: a rebuild puts things in order once

2026-12-27. The patch is the Mac library session's (`reports/mac/step7/quick-rebuild.patch`); reviewed, tested and timed here. An experiment: nothing ships, no cryptographer has reviewed it.

**What changed.** `Store.rebuild` and `key_operations` kept sites, names and slots in order by putting each new one in its place, which moves all behind it. Now they are gathered as they come and sorted once, at the end.
The sort is stable, so of two slots with one tag the later stays, as before. The answers, the random bytes drawn and their order are the same.

**Runs,** the whole harness beside the Rust, 11,659,183 comparisons each, 0 mismatches:

| | built-in | clang |
|---|---|---|
| 0.0.22 | `06375c2a2b2222a6` | `2b87ba267e74d729` |
| 0.0.23, stock | `7fb37eba0e3745ae` | `ad65c613012e4285` |

The Mac library with it, on the main of today, 0.0.22: its cases for `quick` and `slots`, two seeds, both back ends, 262,408 in all, 0 wrong, 0 traps. Its broken copies for the new functions: not run here.

**Broken copies,** 0.0.22: 23 of 23 caught, three of them new: sites, names or slots left unsorted.

**Speed,** 0.0.22, over the Rust's time, two runs each, the median of 15 calls:

| Row | built-in, before | now | clang, before | now |
|---|---|---|---|---|
| `key_operations`, 10,000 logins | 8.79, 8.31 | 0.77, 0.78 | 9.62, 9.49 | 0.82, 0.80 |
| `rebuild`, 10,000 logins | 0.77, 0.80 | 0.61, 0.60 | 0.82, 0.81 | 0.60, 0.60 |
| `key_operations`, 100 logins | 0.75, 0.75 | 0.64, 0.64 | 0.78, 0.79 | 0.66, 0.66 |

No other row moved by more than the runs differ, but the software key's `public_key`, 0.14 before and 0.17 now, whose code the patch does not touch. Over 1.00 before and now: `shared_item` 1.3, the software key's `generate` (0.04 µs) and `from_bytes` (0.05 µs).

**A fault of the harness, mended:** above some 100 to 300 logins its first guess at the answer's size was too small, so it made the whole rebuild twice, and the bench timed both. The answers were right; a rebuild of 10,000 looked like 1.55 before and 1.08 now.
