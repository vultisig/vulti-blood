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

With clang `quick` failed its memory test, before this change too: part of the ECDH's result, which P-256 left on the stack, reached the heap. Wiped since: ecdh-wipe.md.

## Names and sites, and every text of an entry

`merge`'s entry file, which `vault`, `sync`, `actlog`, `passkey`, `quick` and `device` have copies of, had put only an entry's secrets in blocks of their own. The rest (id, host, username, label) was cloned, and a text of up to 23 bytes was left behind in freed memory.
Rust's `Zeroizing<Entry>` in the session's cache leaves none of them. Now a copy of an entry gives every text a block of its own, which the entry's wipe reaches.

| Search of memory after a session whose cache held 150 records (`harness-vault/tests/names.rs`), 0.0.22, both back ends | Before | Now |
|---|---|---|
| ids | 23 | 0 |
| hosts, usernames, labels | 22 each | 0 |

To pay for it, a text past 23 bytes is copied in one step, and the change times go into their map in the map's order, so that nothing in it is moved.

| Port | Full runs, each 0 mismatches | 0.0.22 built-in | clang | 0.0.23 built-in | clang |
|---|---|---|---|---|---|
| merge | two seeds, 18 tests | `dc459074ae551c9f` | `08d1f7819e1d05f4` | `58ee4eeb8837a762` | `2b1d56996eaf3b03` |
| vault | 3,082,836 comparisons | `30cd26dfca4de73a` | not run | `bad488dffa36ea68` | `099694a2a27b33a5` |
| passkey | 1,431,315 | `ff2aeb69009890b7` | not run | `9c20d57f8aa7a44f` | `a5011f2c31c39bcb` |
| actlog | 2,476,151 | `86b3f41da0a85f65` | not run | `21af0c21f352b413` | `c6c32a0fa3e47943` |
| sync | 3,153,052 | `15e07c2ab280631e` | not run | `8d4990b75f319541` | `9a1be1a0b9668a86` |
| device | two seeds, 7 tests | `2a1981cdcee8a44d` | `adbdb3c3a3265104` | `6c6d4c5a234298e7` | `f34dae67a3a53397` |
| quick | 11,659,183, with the rebuild patch on top | `06375c2a2b2222a6` | `2b87ba267e74d729` | `7fb37eba0e3745ae` | `ad65c613012e4285` |

**Speed,** 0.0.22, built-in, two runs each, over the Rust's time. No operation went over 1.00 by this. Between the runs the machine's own speed changed by up to 30%, for both sides alike, so only the ratios say something.

| Moved by 0.03 or more | Before | Now |
|---|---|---|
| `code_pieces`, 100 cards (`vault`) | 0.89 | 0.94 |
| an entry's normal form, all changes of one second (`merge`) | 0.43 | 0.48 |
| stamped, new, a plain login (`merge`) | 0.80 | 0.63 |
| stamped, an edit, a plain login (`merge`) | 0.66 | 0.53 |
| `Changes::names` (`sync`) | 0.35 | 0.30 |
| `Sketch::unpack` (`sync`) | 0.48 | 0.40 |

Over 1.00 before and now, so not from this change: reading an entry 1.10 to 1.27, `stamp` 1.25 to 1.67 (under 10 ns), `shared_item` 1.32, the software key's `generate` 5.4 to 5.6 (0.04 µs) and bytes 1.5 (0.05 µs). `combine` of two alike is 1.00.

**Broken copies on this code**, all caught: `vault` 41, `actlog` 35, `merge` 31, `passkey` 14.

**Not run:** `device`'s speed, arm64.

## Files' names and labels in `quick`

A rebuild and a search left the names and labels of files: in the rows they made, in the keys of the slots they looked up, in what was found. They are wiped now, and a label is looked for once, in sorted order, without a text of its own.

| Whole copies of one file's name or label, 42 files | Before | Now |
|---|---|---|
| after a rebuild | 71 | 0 |
| after `key_operations` | 103 | 0 |
| after a search among entries | 107 | 0 |
| after a search with files | 71 | 0 |

Full runs, 11,659,183 comparisons each, 0 mismatches: 0.0.22 `0a1f7875c2f5fe97`, clang `ebbd15d5316e288a`; 0.0.23 `5e3154a0b6b70993`, clang `625ccd226a1bf44e`.
27 broken copies, 4 of them new. One of the new ones, a file's name left, was **not** caught at first: the test's name was 16 letters, and none of its copies lay where the wipe matters. With a name of 48 letters whose tail is looked for, it is; the sound code passes that on both back ends.

| Over the Rust's time, 0.0.22 | Built-in, before | Now | clang, before | Now |
|---|---|---|---|---|
| a search among 100 files, no key operation | 0.73 | 0.72, 0.73 | 0.78, 0.79 | 0.77, 0.79 |
| `key_operations`, 100 files | 0.71 | 0.68, 0.69 | 0.76, 0.77 | 0.73, 0.74 |

**For the owner:** `share`, `blob` and `vaults` are not under the guard.
