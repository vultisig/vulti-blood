# Short secret texts no longer stay in freed memory

2026-12-26, Linux x86-64, 4 cores, clang 18, built-in LLVM 20. An experiment; nothing ships and no cryptographer has reviewed it.

**The fault.** Blood keeps a text of up to 23 bytes that is cloned in the value itself. A list that grows or is sorted moves its values, and the old bytes stay in memory that is freed as it is. Rust always gives such a text a block of its own.

**The mend.** Copies of what holds a secret are made by `own()` and `twin()` (`blood/merge/entry.blood`, "copying"), which give each secret text its own block.

| | |
|---|---|
| `merge` | `own`, `twin` for entries, files, codes, past passwords and items; `maps` wipes the names it copies |
| `vault`, `sync`, `actlog`, `quick` | use them where an entry, a password or a code is copied |
| `passkey` | only the copied file `entry.blood` changes |
| `sync/seam.blood` | the answer has room from the start |
| `quick` | also the Mac session's `quick-answered.patch` |

No answer changes.

**A guard.** `scripts/check-clones.py` fails on any clone in these packages that is not in `scripts/check-clones.known`. The harness builds of merge, vault, sync, quick, passkey and actlog call it first, so a new clone stops the run. Copies made broken on purpose skip it.

**What shows it**

| Search of memory | Before | Now |
|---|---|---|
| `harness-sync/tests/short.rs`, 150 logins with one password and one code | 764 copies | 0 |
| `harness-quick/tests/wipes.rs`, 40 logins with one password | fails | nothing on heap or stack |
| `harness-merge/tests/wipe.c`, names of an item's fields | fails | nothing |
| `mac/blood-ffi/residue_log.c`, `MANY=1` (on 6bd3b0f5, before the last change of `twin`) | 2 copies | 0 |

`vault`'s session is searched only as `sync`'s copy of it. `actlog` has no such test: only the guard covers its one change.
The searches were run on 0.0.22, `merge`'s on both versions.
The first version of `quick`'s test put the 40 logins in the existing store and thereby hid a key that is not wiped (`slot_key`); they have their own now.

**Runs.** Each harness whole, 0 mismatches in every row. For 0.0.23, upstream's own binary.

| Port | Tests | Comparisons, 0.0.22 | 0.0.23 | Library, 0.0.22 | 0.0.23 |
|---|---:|---:|---:|---|---|
| vault | 15 | 3,082,831 | 3,082,831 | `d89daa8893321513` | `85766ada2ab03fe7` |
| quick | 13 | 11,659,183 | 11,659,183 | `cd3ae89905629c1a` | `fae26db9b0c8be7e` |
| passkey | 10 | 1,431,315 | 1,431,315 | `34fbef4ff53a54cd` | `1d8c9517113b8a41` |
| actlog | 16 | 2,476,151 | 2,476,151 | `b6d749e31e28775d` | `e26f874e0797c1a4` |
| sync | 14 | 3,153,054 | 3,153,052 | `e6c883aef00469c5` | `182114847f8bec74` |

These five on the built-in back end only. `sync`'s count varies from run to run (wipes-and-resync.md).

`merge`: 100,000 cases for each of two seeds, 18 tests. Libraries, clang then built-in: 0.0.22 `52cf6fb8682398d0`, `f1d945f647236428`; 0.0.23 `f87c725717be37d1`, `a7ac813a4e1d5ee3`.

**Broken copies, 0.0.22.** All caught:

| | Caught | On the final code |
|---|---:|---|
| vault, actlog, passkey, merge | 41, 35, 14, 31 | all |
| quick | 18 | `slot_key`, `short_cloned`; the other 16 before the last change of `twin` |
| sync | 126 | `password-cloned`, `code-cloned`, `merge-older-than-deletion`, `resolve-no-title`; the other 122 before it |

At 5% of the cases `sync`'s `together-line-twice` and `resolve-retires-again` were missed; at 40% they are caught, 3 and 4 mismatches.

**Speed** (0.0.22, built-in back end, one thread, two runs each way in turn; Blood's time over the Rust's; the machine's clock varied, so only ratios are compared). The first version of the copies put two operations over 1.00. Now `twin_but` and `twin_without` leave out what is replaced or dropped right after.

| Operation | Before | First version | Now |
|---|---:|---:|---:|
| `code_pieces`, 100 cards | 0.94 to 1.01 | 1.11 | 0.89, 1.03 |
| `stamped`, new, a full login | 0.93 | 1.02 | 0.87, 0.90 |
| `combine`, two alike | 1.02 | 1.05 | 0.99, 1.03 |
| `find` in 100 entries (`quick`) | 0.57 | 0.62 | 0.69, 0.72 |
| `key_operations`, 100 entries (`quick`) | 0.69 | 0.75 | 0.80, 0.89 |

Over 1.00, and before this change too: `merge`'s reading of a login (1.15 to 1.22), `stamp` (about 10 ns), `shared_item` (1.3), the software key's `generate` (0.04 µs) and its bytes in and out (0.05 to 0.07 µs; 1.5 before, 2.0 now). Everything else timed is under 1.00.

**Not run:** the five ports with clang; `quick-answered.patch`'s own claims of speed (the Mac session measured them); arm64.

## `device`, and titles in `quick`

The guard had let the names `title`, `kind` and `folder` pass. Without them it showed that `device` and `quick` cloned an item's title and kind. Both use `own` now, for field names too, and the guard covers `device`. A title that `quick` keeps as the name of a row is still
cloned: Rust does not wipe it there either.

| Search of memory, 0.0.22 | Before | Now |
|---|---|---|
| `harness-device/tests/device.rs`, 60 items with one 16 letter title, both back ends | 540 places | 0 |
| `harness-quick/tests/wipes.rs`, `shared_item`, a card with a 16 letter title, built-in | whole copies on the stack | 0 |

| Port | Runs, 0.0.22 and 0.0.23, 0 mismatches | Library, 0.0.22 | 0.0.23 |
|---|---|---|---|
| device | 100,000 cases for each of two seeds, both back ends | clang `812f976a64e3b258`, built-in `f4b72c7a421d15f9` | `263a8273404f4d64`, `57d6f518c0e79d22` |
| quick | 11,659,183 comparisons, built-in | `0cdc214a9a3778ad` | `8c7306933a714587` |

Broken copies, 0.0.22: `device` 13 of 13, `quick` 19 of 19, and on this code `sync` 126 of 126 (two of them only at 40% of the cases).

Speed of `device`, 0.0.22, built-in, over the Rust's time, two runs: seal 0.92, 0.93; open 0.95; `quick_view` of 200 logins 0.91, 0.92; `changed_since` 0.76, 0.77; **`quick_view` of 200 items 1.11** (a new row; 1.08 to 1.10 before this change).
`quick` was not timed again; `shared_item` no longer copies the whole item for its title.

**Known: with clang `quick` fails its memory test**, before this change too: part of the ECDH's result, which P-256 leaves on the stack, reaches the heap. A wipe is on `vulti-wip/ecdh-wipe`, its checks running.

**For the owner:** `share`, `blob` and `vaults` are not under the guard.
