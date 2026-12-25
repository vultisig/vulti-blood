# sync.rs in Blood (experiment, 2026-12-25)

EXPERIMENT. Nothing here ships, none of it is production ready, and no
cryptographer has read it. Blood 0.0.22, Linux x86-64. The reference is the
real `vulti-core` at `vultisig/vulti` `3f6bfc16`.

## State

**SLOW on two rows, so not done by decision 13:** reading a log or a delta of
long texts from JSON (1.03 and 1.13 of Rust's time in the last run; between
0.96 and 1.23 over several). The cause is in `blood/sjson`; a patch for its
owner is under "Speed against Rust". Every other operation takes no longer than
the Rust's.

**Correct, as far as tested.** Every function of `sync.rs` is in Blood and
gives what the Rust gives in every comparison: **6,305,374 over two seeds, 0
mismatches**, 263,104 of them of whole reconciles and resolves. The core's own
sync tests pass, 5,725 of their calls run in Blood too and alike (532 more, on
big logs, were not compared). Every pin of `hash_pins.rs` that is sync.rs's
comes out. All 124 broken copies are caught.

**Nothing of a key or a password was found on the stack** after a reconcile or
a resolve, with either back end.

**Open**

- The packages under this one still change. All results here are of the copies
  committed with them; after a resync (`harness-sync/sync-copies.sh`; the build
  stops while a copy is stale) everything below is to be run again.
- Not checked: listed at the end.

**For the owner:** four points, near the end.

## What is where

| Path | Lines | What |
|---|---|---|
| `blood/sync/log.blood` | 701 | `Batch`, `VaultLog`, `Summary`, `Delta` and their JSON; `split`, `add`, `delta_for`, `apply`, `mend`, `merge_from`, `retire_all` |
| `blood/sync/packed.blood` | 159 | packed summaries and deltas |
| `blood/sync/sketch.blood` | 219 | `Sketch`, `fingerprint`, `delta_for_sketch` |
| `blood/sync/rules.blood` | 404 | the rules on entries alone |
| `blood/sync/reconcile.blood` | 996 | `scan`, `reconcile`, `reconcile_merging`, `reconcile_copies`, `resolve`, folds and joins |
| `blood/sync/error.blood`, `seam.blood` | 26, 372 | errors; the C function of the tests |
| `blood/sync/log_tests.blood`, `reconcile_tests.blood` | 124, 160 | 12 tests |
| `harness-sync` | about 3,800 | generators, tests, `broken.py`, `core-tests`, benchmark, `tools/` |

Every function of `sync.rs` is ported, private ones too; the `Debug` forms are
not (Blood prints none of these types). Every other file in `blood/sync` is a
copy (`harness-sync/sync-copies.sh`, `--check` run by the build):

- `v_*.blood`, under `sync.vault`: `blood/vault`'s own files, and what
  `blood/vault` copies, made from the same sources by its own script, which
  mine runs. So there is one P-384, one P-256 and one JSON reader,
  `blood/shares`'.
- `login_page.blood`, `lp_*.blood`: `blood/login_page`, brought up to `3f6bfc16`
  by `login_page_patch.py` (its Blood is of an older Rust): `url_host` and
  `of_proposal` ask sites.rs.

**Differences from the Rust, none in what comes out:** `Summary`'s
two sets are one block of text each, and `Delta.retired` is a list in order,
where Rust has a `BTreeSet` and a `BTreeMap`. The session
is borrowed `mut` by what reads records. The caller's merge
(`reconcile_merging`) is a service, `Merging`. A `Reconciled` is the caller's
to wipe (`Reconciled.wipe`): Rust does not wipe one either. After an error the
live entries read so far are wiped too, which Rust leaves.

| Done in Blood | Answered by the harness in Rust |
|---|---|
| everything of sync.rs, and below it vault, seal3, vault3, ML-KEM, ML-DSA, P-384, merge, login_page, sites | random bytes: one seeded stream for both sides |
| | the Public Suffix List |
| | the caller's merge |

## Against the Rust

Each case comes from a seed and its number and replays from them
(`src/run.rs`). A log is compared as bytes after every call that may change it,
after an error too. For `reconcile` and `resolve` the whole result is compared
and how many random bytes were taken. The Blood library is linked statically
and `build.rs` stops without it, so **no test here can be skipped for want of
Blood**.

| Test | Cases a seed | Comparisons, both seeds | Mismatches | What |
|---|---|---|---|---|
| json_read_and_written | 60,000 | 360,000 | 0 | a log, a summary, a delta read and written, half of them damaged |
| packed | 60,000 | 480,000 | 0 | both packed, and packed bytes read, good and damaged |
| twice_and_out_of_order | 40,000 | 621,470 | 0 | lists no device sends: ids twice, in no order |
| split | 12,000 | 24,000 | 0 | `Delta::split`, whole parts |
| summaries_and_sketches | 60,000 | 720,000 | 0 | `summary`, `delta_for`, `fingerprint`, counts, `sketch`, its bytes, `delta_for_sketch` |
| applying | 40,000 | 160,000 | 0 | `apply`, `merge_from`: good, forged and damaged batches |
| mending | 12,000 | 72,000 | 0 | `mend`, by way of `resolve`; once only |
| rules | 200,000 | 3,600,000 | 0 | `edit_changes`, `note_edit`, `proposal_key`, `names_released_site`, both accepted ids; `normalize_login_url`, `released_site`, `site_of_login` |
| reconcile_and_resolve | 24,000 | 263,104 | 0 | the three reconciles and `resolve`, over up to three rounds |
| many_batches | 1,200 | 4,800 | 0 | `retire_all`: up to 1,030 records at once, 30 to 38 batches held |
| **all** | 509,200 | **6,305,374** | **0** | |

What the cases hold: logs with misnamed, damaged and foreign records and
batches; batches that list ids out of order, twice, or more than 1,024; entries
from small sets of ids, sites, names, passwords and dates, so that they meet;
early copies as this version and as a released one names them; hosts that the
two read differently; shared hosts; Edits, Retires, note Edits, agents' saves;
dates at the end of time; records of a later version.

**The core's own tests** (`core-tests.py`): vulti-core's test files, unchanged,
run against a `vulti_core` that is the real one, but every `reconcile` and
`resolve` in them also runs in Blood from the same bytes and must give the same.

19 files, 154 tests passed, 0 failed (2 are ignored in the core too). **5,725 calls compared, no
difference** (61 of them on logs of over 300 records; 532 more of those were not compared, because
Blood's session here is new at each call and opens every record again).
`hash_pins.rs` is not run this way: it pins what a reconcile writes from the
test's own random bytes, and here both sides get others. Its pins are next.

**Pins** (`tests/pins.rs` looks each up in the core's own file): `log`,
`fingerprint`, `sketch`, `accepted entry id`, `accepted login id`, `log,
reconciled`, `fingerprint, reconciled`, and `code pieces` of what Blood's
reconcile gave. `released-fold.json`, written by a released core: both its
deltas are read, packed and taken in as Rust does, and `sync_released.rs`
above reconciles them.

`blood test` and `blood test --release`: 12 of 12.

### Ties

`UnlockedVault::cached_version` takes the newest version of an entry that the
session has read. When two have one `updated_at`, it takes the one its
`HashMap` gives last (`vault.md`, "For the owner" 1). In a sync this decides
the `stamps` of what the same call writes next for that entry: a label applied
at once, a deletion, an Update. So Rust has a set of right answers there, and
Blood gives one of them (the version read last: the greatest record id).

The differential accepts exactly that set: only when the log holds such a tie,
and the answers differ, the real Rust is asked again from the same start with
new sessions, up to 400 times, until it gives Blood's answer to the byte. Any
other difference is a mismatch. It mattered in 76
and 111 calls of the two seeds, and Rust gave Blood's answer every time.

## The harness can fail

`broken.py` builds each copy outside the repo and runs one test, to its third
mismatch.

| Fault | Test | Mismatches / comparisons |
|---|---|---|
| search-stops-short | applying | 4 / 14 |
| batch-count-little-endian | applying | 4 / 12 |
| ecdsa-not-checked | applying | 3 / 860 |
| mldsa-not-checked | applying | 3 / 64 |
| bad-der-a-bad-retirement | applying | 4 / 86 |
| batch-id-not-checked | applying | 3 / 32 |
| batches-always-written | json_read_and_written | 3 / 15 |
| null-batches-taken | json_read_and_written | 3 / 3006 |
| split-by-record-only | split | 3 / 5 |
| split-big-counts | split | 3 / 9 |
| split-one-byte-more | split | 3 / 75 |
| split-frame | split | 3 / 530 |
| added-though-retired | mending | 3 / 231 |
| delta-sends-retired | summaries_and_sketches | 3 / 60 |
| delta-all-batches | summaries_and_sketches | 4 / 24 |
| apply-changes-first | applying | 4 / 8 |
| apply-huge-wins | applying | 3 / 218 |
| apply-huge-from-1024 | applying | 4 / 92 |
| apply-tie-other-way | applying | 4 / 56 |
| apply-takes-their-batch | applying | 3 / 22 |
| apply-counts-known | applying | 3 / 54 |
| apply-keeps-unnamed | applying | 3 / 36 |
| apply-drops-always | applying | 3 / 114 |
| mend-every-time | mending | 3 / 15 |
| mend-not-refiled | mending | 3 / 63 |
| mend-keeps-records | mending | 3 / 438 |
| mend-id-not-checked | mending | 3 / 45 |
| mend-list-not-checked | mending | 3 / 27 |
| pack-takes-capitals | packed | 3 / 304 |
| pack-no-prefix-needed | packed | 3 / 9656 |
| unpack-more-after | packed | 3 / 132 |
| settle-keeps-first | twice_and_out_of_order | 3 / 38 |
| settle-not-sorted | twice_and_out_of_order | 3 / 46 |
| walk-stands-still | summaries_and_sketches | 3 / 30 |
| sketch-tag | summaries_and_sketches | 3 / 12 |
| sketch-padding-taken | summaries_and_sketches | 3 / 11916 |
| sketch-out-of-range | summaries_and_sketches | 3 / 9552 |
| sketch-equal-dropped | summaries_and_sketches | 3 / 840 |
| fingerprint-without-tags | summaries_and_sketches | 4 / 18 |
| edit-notes-and-line | rules | 3 / 5220 |
| edit-piece-a-code | rules | 3 / 32166 |
| edit-old-form-clears-notes | rules | 3 / 486 |
| note-edit-of-any-item | rules | 3 / 108 |
| edit-by-its-new-name | rules | 3 / 18 |
| released-site-as-written | rules | 3 / 162 |
| login-id-without-zero | rules | 3 / 81 |
| a-file-by-its-login | rules | 3 / 324 |
| page-host-not-normalised | rules | 3 / 252 |
| later-by-none | reconcile_and_resolve | 4 / 34 |
| marker-keeps-file | reconcile_and_resolve | 3 / 1148 |
| passkey-has-a-login | reconcile_and_resolve | 4 / 4210 |
| locked-delete-taken | reconcile_and_resolve | 3 / 104 |
| locked-item-edit-taken | reconcile_and_resolve | 3 / 572 |
| locked-passkey-edit-taken | reconcile_and_resolve | 3 / 19478 |
| accepted-keeps-page | reconcile_and_resolve | 3 / 126 |
| accepted-keeps-sites | reconcile_and_resolve | 3 / 164 |
| accepted-label-as-sent | reconcile_and_resolve | 3 / 126 |
| accepted-keeps-piece | reconcile_and_resolve | 4 / 100 |
| together-newest-only | reconcile_and_resolve | 3 / 660 |
| together-history-not-capped-by-now | reconcile_and_resolve | 3 / 3562 |
| together-old-name | reconcile_and_resolve | 3 / 5852 |
| together-line-twice | reconcile_and_resolve | 3 / 12484 |
| together-edit-carries-code | reconcile_and_resolve | 3 / 5498 |
| together-factor-of-any | reconcile_and_resolve | 3 / 12732 |
| together-page-of-newest | reconcile_and_resolve | 3 / 5452 |
| stays-by-date-only | reconcile_and_resolve | 3 / 104 |
| fill-in-from-oldest | reconcile_and_resolve | 3 / 354 |
| past-eleven | reconcile_and_resolve | 3 / 5466 |
| past-not-sorted | reconcile_and_resolve | 3 / 1744 |
| past-of-copy-itself | reconcile_and_resolve | 3 / 3396 |
| two-codes-joined | reconcile_and_resolve | 6 / 62 |
| scan-tie-by-lower-id | reconcile_and_resolve | 6 / 62 |
| scan-drops-later-version | reconcile_and_resolve | 4 / 86 |
| merge-older-than-deletion | reconcile_and_resolve | 4 / 392 |
| copies-merge-too | reconcile_and_resolve | 4 / 24 |
| copies-app-records-not | reconcile_and_resolve | 4 / 11030 |
| custom-merged-again | reconcile_and_resolve | 4 / 426 |
| custom-dated-now | reconcile_and_resolve | 3 / 444 |
| marker-left-full | reconcile_and_resolve | 4 / 16 |
| marker-same-date | reconcile_and_resolve | 3 / 34 |
| fold-taken-for-deletion | reconcile_and_resolve | 4 / 712 |
| shared-host-deletion-counts | reconcile_and_resolve | 4 / 2090 |
| edit-newer-than-deletion-goes | reconcile_and_resolve | 4 / 7212 |
| own-fold-edit-goes | reconcile_and_resolve | 4 / 1336 |
| note-edit-of-deleted-kept | reconcile_and_resolve | 4 / 1444 |
| released-edits-not-moved | reconcile_and_resolve | 4 / 62 |
| released-edits-to-oldest | reconcile_and_resolve | 3 / 398 |
| agent-change-a-login | reconcile_and_resolve | 3 / 394 |
| saves-dated-ahead-win | reconcile_and_resolve | 3 / 4832 |
| taken-id-taken-again | reconcile_and_resolve | 3 / 6672 |
| deleted-login-not-later | reconcile_and_resolve | 3 / 358 |
| born-later-than-changed | reconcile_and_resolve | 3 / 342 |
| same-save-asked-twice | reconcile_and_resolve | 3 / 228 |
| same-save-lowest-stays | reconcile_and_resolve | 3 / 228 |
| label-waits | reconcile_and_resolve | 4 / 646 |
| held-line-when-notes | reconcile_and_resolve | 3 / 1036 |
| held-factor-unnamed | reconcile_and_resolve | 3 / 148 |
| fold-into-later-login | reconcile_and_resolve | 4 / 100 |
| fold-across-released-sites | reconcile_and_resolve | 6 / 612 |
| fold-own-copy-first | reconcile_and_resolve | 4 / 54 |
| fold-dated-now | reconcile_and_resolve | 3 / 54 |
| fold-loses-history | reconcile_and_resolve | 4 / 380 |
| fold-empties-notes | reconcile_and_resolve | 3 / 34 |
| join-other-passwords | reconcile_and_resolve | 4 / 16 |
| join-retired | reconcile_and_resolve | 6 / 208 |
| join-deletes-by-newest | reconcile_and_resolve | 3 / 100 |
| join-not-filled-in | reconcile_and_resolve | 3 / 114 |
| pending-names-the-gone | reconcile_and_resolve | 3 / 264 |
| entries-keep-stamps | reconcile_and_resolve | 5 / 16 |
| brought-back-still-deleted | reconcile_and_resolve | 3 / 238 |
| blob-of-live-gone | reconcile_and_resolve | 3 / 14782 |
| resolve-retire-as-new | reconcile_and_resolve | 4 / 546 |
| resolve-end-of-time | reconcile_and_resolve | 4 / 1690 |
| resolve-updates-deleted | reconcile_and_resolve | 4 / 1468 |
| resolve-retires-again | reconcile_and_resolve | 4 / 9288 |
| resolve-label-as-sent | reconcile_and_resolve | 3 / 1330 |
| resolve-no-title | reconcile_and_resolve | 3 / 3938 |
| resolve-no-history | reconcile_and_resolve | 6 / 54 |
| resolve-keeps-the-save | reconcile_and_resolve | 4 / 10 |
| retire-order | reconcile_and_resolve | 5 / 16 |
| retire-merges-early | many_batches | 4 / 26 |
| retire-1025-a-batch | many_batches | 3 / 10 |
| retire-keeps-small-batches | many_batches | 3 / 10 |
| retire-full-batches-not-counted | many_batches | 4 / 18 |

Not caught at first, each closed by a case made for it: a batch filed under
another's name; the deletion of a login on a shared host that a released
version may have folded; an Edit that a fold itself left; an Edit for a site
between two logins on it; a save dated as the deletion of its login; an early
copy as two versions name it; two spellings of one address that a released
version reads as two; a Retire of a login retired already. One was no fault:
`together-lines-from-first` (a save that sets the notes never adds a line).

## Constant time (x86-64, `--release`)

`tools/run-ct.sh`, once with Blood's own LLVM (the release default) and once
with `BLOOD_RELEASE_CC=clang`, using harness-ct's tools unchanged.

**No function of `sync.rs`'s part has a key.** The session's keys are in
`UnlockedVault`, which these files never look into (`grep '\.keys'` finds none).
They go through `seal_exact`, `seal_entry`, `open_record_cached`,
`open_authored`, `stamped` and `sign_retirement`.

**What sync does with secrets is with text**: passwords and notes are compared,
sorted by, trimmed and hashed as they are, and branch on their content and
length, exactly where the Rust does. Three examples: `held_only_by` compares two
passwords; `join_same_logins` sorts logins by password (Rust: a `BTreeMap` with
the password in its key); `hold` hashes a whole save, its password in it.

**Watched** (valgrind, `m` and `k` marked): what was decrypted is marked with
them, so most places are text. `tools/sort_taint.py` sets the cryptography apart
and lists it.

| Whose code | LLVM: places / functions | clang |
|---|---|---|
| cryptography | 261 / 33 | 273 / 33 |
| SHA-256 (of texts, records and messages) | 50 / 7 | 53 / 7 |
| sync.rs's own part | 85 / 19 | 87 / 19 |
| vault.rs's part | 41 / 7 | 45 / 7 |
| entries, JSON, merge, sites as text | 382 / 33 | 391 / 33 |
| the harness and its suffix list | 117 / 14 | 115 / 15 |
| std (text, maps, copying) | 758 / 54 | 772 / 54 |
| other | 2 / 2 | 2 / 2 |

In the cryptography, the same functions with both back ends (`std.crypto`'s
AEAD, HMAC and `ct_eq` besides, on lengths and results):
`pqid.mldsa.eta_block`, `pqid.mldsa.expand_s`, `pqid.mldsa.pack_hint`, `pqid.mldsa.sample_in_ball`, `pqid.mldsa.sample_uniform4`, `pqid.mldsa.sign_mu`, `seal3.HybridSecret.from_parts`, `seal3.mlkem.sample_ntt`, `seal3.mlkem.sample_ntt4`, `seal3.open_one`, `seal3.seal_one`, `shares.c384.public`, `shares.p384.Scalar.from_bytes`, `shares.p384.der_of_sig`, `shares.p384.der_put_int`, `shares.p384.encode`, `shares.p384.scalar_of`, `shares.p384.sig_scalars`, `shares.p384.sign_prehash`, `shares.p384.sign_with`, `vault3.p384_scalar`.

Those are the ones that `vault.md`, `mldsa.md` and `linux-ct-primitives.md`
explain: whether a scalar is in range or zero, whether a point is the
identity, whether a tag was right, ML-KEM's and ML-DSA's rejection sampling, ML-DSA's accept-or-retry,
the hint and the DER form of a finished signature, lengths of what is sealed.
No other branch or address on a key was found.

`branch_budget.py p384`: every function of P-384 in this library is within its
budget with both back ends. It also says FAIL for `point_eq`,
`Scalar.sub` and `Scalar.eq`, which are not here: nothing in a sync calls them.

**The stack overwrite is in the release library** (objdump, both back ends):
`seal3.overwrite` calls `memset` for 0x18000 bytes, and is called after the
seal and after the opening of every record.

## What stays in memory

`secrets residue`: 768 KiB of stack filled with a pattern, one operation, then
each secret looked for: whole copies / longest run / bytes in all. A copy left
on purpose is found, one wiped is not. Looked for: `m`, `k`, the entry key's
scalar in both orders of its bytes, the ML-KEM seed, the author and code keys,
both retire keys, and five texts of 32 bytes: a password that stays, one that
lost, one taken in, one that waits, notes that merge.

| operation | side | stack used, KiB | found |
|---|---|---|---|
| empty_log | blood | 125 | none |
| empty_log | rust | 38 | none |
| reconcile | blood | 204 | none |
| reconcile | rust | 156 | none |
| resolve_update | blood | 194 | none |
| resolve_update | rust | 146 | none |
| resolve_new | blood | 194 | none |
| resolve_new | rust | 146 | none |

With clang the same, 1 to 6 KiB deeper.

Making a session from its secret, which only the harness does, left the entry
key's scalar whole on the stack, in the order of its limbs. The seam now
overwrites the stack after it, as `VaultPublic.unlock` does; before that the
table had 40 of its 48 bytes after `reconcile`. (Told to the owner of
`blood/vault`, whose own check now looks for that form.)

Not looked at: the heap, registers, changed forms of a key other than these.

## Speed against Rust

One thread, 25 batches of each side in turns, load average 1.14, 1.24, 2.23 at the
start. What an operation works on is made before the clock
starts, on both sides, and what it changes is copied while the clock stands.
The benchmark is a library of its own (`run-bench.sh`). Blood's own LLVM.
The log: 1,500 records of 1.6 KB, 1,000 retired. The vault: 200 logins.

| Operation | Blood µs, fastest | Rust µs | ratio | Blood µs, median | Rust µs | ratio |
|---|---|---|---|---|---|---|
| VaultLog from JSON, 5 MB | 2012.59 | 1910.84 | 1.05 | 2040.99 | 1982.96 | 1.03 |
| VaultLog to JSON | 762.00 | 2077.01 | 0.37 | 786.71 | 2208.20 | 0.36 |
| add | 1.06 | 3.23 | 0.33 | 1.08 | 3.32 | 0.33 |
| summary | 12.52 | 78.11 | 0.16 | 12.77 | 80.26 | 0.16 |
| delta_for, half | 455.05 | 532.84 | 0.85 | 463.91 | 543.67 | 0.85 |
| fingerprint | 129.92 | 139.10 | 0.93 | 133.03 | 143.07 | 0.93 |
| sketch | 509.82 | 546.58 | 0.93 | 521.52 | 561.96 | 0.93 |
| Sketch::pack | 7.73 | 17.68 | 0.44 | 7.87 | 19.35 | 0.41 |
| Sketch::unpack | 12.36 | 26.71 | 0.46 | 12.75 | 27.50 | 0.46 |
| delta_for_sketch, half | 951.50 | 967.21 | 0.98 | 975.19 | 993.83 | 0.98 |
| apply, 750 records, 1 batch | 2103.53 | 14271.32 | 0.15 | 2651.78 | 16092.86 | 0.16 |
| merge_from, the same | 2835.07 | 15393.45 | 0.18 | 3589.72 | 19669.64 | 0.18 |
| Summary::pack | 52.80 | 664.21 | 0.08 | 60.24 | 683.56 | 0.09 |
| Summary::unpack | 39.11 | 254.34 | 0.15 | 40.49 | 284.20 | 0.14 |
| Delta::pack | 1149.41 | 14318.25 | 0.08 | 1215.54 | 14541.38 | 0.08 |
| Delta::unpack | 280.54 | 2375.67 | 0.12 | 306.75 | 2492.24 | 0.12 |
| Delta::split, 900 KB | 30.38 | 51.41 | 0.59 | 39.91 | 71.33 | 0.56 |
| Delta from JSON | 543.50 | 451.39 | 1.20 | 630.01 | 557.34 | 1.13 |
| Summary from JSON | 52.25 | 162.28 | 0.32 | 53.72 | 168.25 | 0.32 |
| Summary to JSON | 35.83 | 49.91 | 0.72 | 38.85 | 52.91 | 0.73 |
| Delta to JSON | 362.13 | 901.32 | 0.40 | 367.89 | 944.40 | 0.39 |
| len, version, batch_count | 0.00 | 0.00 | 0.50 | 0.00 | 0.00 | 0.50 |
| edit_changes | 0.03 | 0.17 | 0.17 | 0.03 | 0.18 | 0.17 |
| accepted_save_id | 0.17 | 0.27 | 0.65 | 0.18 | 0.27 | 0.64 |
| proposal_key | 0.09 | 0.13 | 0.71 | 0.09 | 0.13 | 0.72 |
| names_released_site | 0.16 | 0.22 | 0.73 | 0.17 | 0.23 | 0.74 |
| accepted_entry_id | 0.21 | 0.30 | 0.69 | 0.21 | 0.31 | 0.67 |
| note_edit | 0.00 | 0.00 | 0.42 | 0.00 | 0.00 | 0.45 |
| Changes::names | 0.01 | 0.04 | 0.34 | 0.01 | 0.04 | 0.34 |
| reconcile, 200 records, a new session | 70788.29 | 152625.78 | 0.46 | 111314.74 | 226973.49 | 0.49 |
| reconcile, 200 records, all read before | 1074.24 | 4524.57 | 0.24 | 1292.31 | 5308.93 | 0.24 |
| reconcile, and a save that waits | 1004.32 | 4196.13 | 0.24 | 1277.72 | 5429.83 | 0.24 |
| reconcile_copies, all read before | 725.15 | 3211.59 | 0.23 | 981.39 | 4089.82 | 0.24 |
| reconcile_merging, all read before | 701.43 | 3213.73 | 0.22 | 757.48 | 3433.61 | 0.22 |
| resolve, Reject | 776.12 | 3486.98 | 0.22 | 824.75 | 3699.22 | 0.22 |
| resolve, AddAsNew | 1143.58 | 4091.12 | 0.28 | 1447.62 | 5232.71 | 0.28 |
| resolve, Update | 1231.11 | 4372.29 | 0.28 | 1466.11 | 5241.65 | 0.28 |

**Done for speed** (ratio of the medians, before and after): `Summary` as one
block of text for each set (`summary` 3.32 to 0.16), `Delta.retired` as a list
in order, and `delta_for` one walk along both logs (1.66 to 0.85); `split` looks
at a batch once, not at each of its retirements (1.86 to 0.56); a sketch asked
by the quotient of the hash (1.25 to 0.98); hashing from one buffer
(`fingerprint` 1.12 to 0.93). A new session's reconcile went from 1.24 to
0.49 with the P-384 that `blood/shares` took in at `5beed0c` and the
`blood/seal3` of `30ac985`. `delta_for_sketch` is
close to 1.00, and moves by a few hundredths.

**Still over 1.00:** `VaultLog from JSON` and `Delta from JSON`, both reading
records of 3 KB as text. It is `blood/sjson`'s scan, 44% of the instructions
of `VaultLog.parse`: `plain_end` goes 16 bytes at a time. With 32 at a time
after a text's first 64 bytes the two were 0.87 to 0.91 and 0.78 to 0.91 in
three runs, against 0.96 to 1.08 and 1.03 to 1.23 without, in the same three.
The change is `reports/crypto/sync/sjson-wide-scan.patch`, for `blood/sjson`'s
owner; its ten Blood tests pass with it, its harness was not run.

## For the owner (nothing was changed; the port does what Rust does)

1. **The tie above.** Two devices that hold the same log can write versions of
   an entry with other `stamps`, so other records, from the same reconcile.
   By reading, they settle as any two versions do;
   not tested with two devices.
2. **The guess at a deletion's reason** (`sync.rs`'s own comment,
   `known_limitation_...`): a deletion dated one second after the version it
   beat is taken for a fold's or a join's, and a change that waited for that
   login brings it back. Ported as it is.
3. **One stored piece of a code stops every reconcile.** `reconcile` fails with
   `BadOtpauth` when it must write a version of an entry whose code is a quick
   store's piece, and leaves the log partly changed; the next one fails the same
   way (144 of 144 cases). No session writes such an entry (`seal_exact` refuses it), so it takes
   a fault of another version. The cases here make them by hand.
4. **`apply`'s last check of a retirement's batch cannot fail** (`!checked ...
   && !self.batches...`): every batch there is of one of the two kinds. Left
   out of the port; no input tells the two apart.

## Run it again

    harness-sync/build-blood.sh
    python3 -I harness-sync/run-tests.py                                # the first seed
    VY_SEED=0x2025122500000002 python3 -I harness-sync/run-tests.py     # the second
    python3 -I harness-sync/core-tests.py
    python3 -I harness-sync/broken.py <scratch folder>
    harness-sync/tools/run-ct.sh llvm <folder>; harness-sync/tools/run-ct.sh clang <folder>
    harness-sync/run-bench.sh
    (cd blood/sync && blood test && blood test --release)

One case alone: `VY_FIRST=<case> VY_CASES=1` and the test's name.

## Not checked

- arm64, or any other compiler or build than these two.
- Timing by measurement. The review is one run of each operation and a
  reading, not a proof: valgrind sees only the paths taken.
- The heap after a call, registers, changed copies of a secret.
- Two threads on one session: Rust has a mutex on the cache, Blood none.
- Fleets that mix this port with a RELEASED core (`336499a`), as the earlier
  design below proposed: only `sync_released.rs`'s fixture stands for them.
- A Blood session that lives across calls: the harness makes a new one each
  time. What `sync.rs` does hangs on nothing a session read before (each call
  reads the whole log first), but the cache itself was only tested by
  `blood/vault`'s harness.

## The earlier session's hand-off (superseded; its design notes stand)

**State: stopped during setup. No line of `sync.rs` is ported yet, no harness
exists, nothing was tested. What exists is the package skeleton, the copies of
the Blood packages the port stands on (they pass `blood check`), and the design
below, which came from reading the Rust and the hardening reports.** Nothing
was committed.

### What is on disk

| Path | What | State |
|---|---|---|
| `blood/sync/package.blood`, `.gitignore`, `AGENTS.md` | package `sync`, FFI symbols `vy_*` | written |
| `blood/sync/*.blood` (20 files) | COPIES made by `harness-sync/sync-copies.sh`, namespace `sync.*` | `blood check` says `ok: check`; no test run |
| `harness-sync/sync-copies.sh` | writes the copies; `--check` says which differ | run once, works |
| `harness-sync/login_page_patch.py` | the three changes that make the `login_page` copy align-core's | run once, output read, untested |
| `harness-sync/src`, `harness-sync/tests` | empty | not started |

Not written: `sync.blood` (the port), the vault.rs extracts, `seam.blood`, any
Blood test, the Rust harness crate, the differential, the fleet model, the
released-core mix, the constant-time review, speed and size. `harness-sync` is
not yet in the `exclude` list of the root `Cargo.toml` (it must be added when
its `Cargo.toml` is written, or the workspace glob `harness-*` picks it up).

### The copies, and where they came from

Reference Rust: the `align-core` worktree of the Vulti repository at `3f6bfc1`
(`crates/vulti-core/src/sync.rs`, last changed in `75f41fa`).

| Copy in `blood/sync/` | Source | Source commit (vulti-blood) | Changed? |
|---|---|---|---|
| `sjson.blood` | `blood/sjson/sjson.blood` | `70ec577` | namespace only |
| `entry.blood` | `blood/merge/entry.blood` | `70ec577` | namespace only |
| `activity.blood` | `blood/merge/activity.blood` | `70ec577` | namespace only |
| `merge.blood` | `blood/merge/merge.blood` | `70ec577` | **yes**: `combine` asks `sync.sites.clean_alt_hosts` (service `Psl`) instead of a passed-in domain list; `is_app_record` made `pub` |
| `sites.blood` | `blood/quick/sites.blood` | uncommitted (another agent's, in progress) | `ipv4`, `show_ipv4` made `pub` |
| `text.blood`, `casing.blood` | `blood/item/` | `70ec577` | namespace only |
| `login_page.blood`, `lp_quick_host.blood`, `lp_health_url.blood`, `lp_text.blood` | `blood/login_page/` | `76ea4dc` | **yes**, by `login_page_patch.py`: `url_host` uses sites.rs's `normalize_host`, `ends_in_number`, `ipv4`; its own three helpers removed; `of_proposal(login_url, host)` asks sites.rs itself |
| `p384_{mont,params,point,ecdsa}.blood` | `blood/p384/` | `0badd23` | namespace only |
| `mldsa_{params,field,poly,mldsa}.blood`, `pqid.blood` | `blood/mldsa/` (`0668d0d`), `blood/pqid/` (`5a7f6e0`) | | namespace only |

Why the changes: `merge.rs` is the same in align-core as at blood/merge's pin
(`f20e784a`; one visibility word differs), but `sites.rs`, `login_page.rs`,
`item.rs`, `totp.rs`, `passkey.rs` and `vault.rs` moved since the pins. Only
the login_page and merge call sites were adapted. **Not yet checked: that
`entry.blood` reads and writes align-core's `Entry` JSON byte for byte** (same
25 members by reading; `Totp`, `Passkey`, `Item` not compared). The first
harness test should be that.

### Findings from reading that shape the port

1. **`reconcile` needs far more of `vault.rs` than verification.** `scan`,
   `write`, `wrote`, every `seal_exact`/`seal_entry` and `retire_all` call
   `UnlockedVault` functions that are `pub(crate)` (`seal_exact`, `stamped`,
   `open_record_cached`, `trim_opened`, `open_authored`, `sign_retirement`).
   `vault.rs`, `vault3.rs`, `seal3.rs` have no Blood port. Plan: a small Blood
   service `Session` with three host operations, raw crypto only:
   `open(sealed) -> (body, authenticated)` (fails on decrypt, bad record JSON
   or bad tag), `seal(body, authored) -> sealed`, `sign_retirement(message) ->
   (ec DER, pq)`. Everything else stays in Blood: entry JSON, `stamped`,
   `compact`, `seal_exact`'s rules (piece of a code refused with `BadOtpauth`;
   a marker's history and login page dropped), the session cache. The Rust
   harness implements the three host calls as the temporary seam.
2. **The host side cannot call the real private functions.** It has to be a
   transcription with the same crates, checked against the real ones: `m` is
   the first 32 bytes `VaultPublic::create` draws from its generator, so a
   recording generator gives it; then author key = HKDF-SHA256(`m`,
   `vulti/author-key/v3`), entry secret = `seal3::HybridSecret::from_parts`
   (P-384 scalar = SHA-384 of length-prefixed dst `vulti/entry-key/v3` and
   `m`, reduced; KEM seed = HKDF 64 bytes `vulti/entry-kem/v3`), retire keys
   likewise (`vulti/retire-ec/v3`, `vulti/retire-pq/v3`); `seal3::seal`,
   `seal3::open`, `PqIdentity::sign_in` are public. Check: the derived public
   keys must equal the `VaultPublic`'s, and every byte comparison with a real
   Rust device then validates it.
3. **The session cache need not live across calls.** After `scan` it is
   exactly "every record of the log that opens", whatever it held before, and
   both `reconcile` and `resolve` scan before they use it. So exports can be
   stateless (log JSON in, log JSON out). The app's own
   `UnlockedVault::seal_entry` between reconciles is vault.rs, not ported: in
   the fleet model it stays on the device's Rust session.
4. **`mended` (`#[serde(skip)]`) must cross the FFI as an explicit flag**, or
   a Blood device would mend on every call where a Rust device mends once per
   load.
5. **Batch verification**: `Batch::verify` maps bad hex and bad DER to
   `Malformed`, a failed ECDSA or ML-DSA check (and a wrong ML-DSA length) to
   `BadRetirement`, in the order ec hex, DER, ECDSA, pq hex, key hex, ML-DSA.
   `p384.sig_of_der` + `p384.verify` and `pqid.PqPublic.verify_in` cover it;
   both ports are finished, so no Rust seam is needed for verification.
   `VaultPublic`'s JSON holds `retire_ec` as upper-case hex of SPKI DER: pass
   the SEC1 bytes and the `retire_pq` hex text to Blood instead.
6. **`serde_json::to_string(&p.entry)` is hashed to find the same save sealed
   twice**: `entry.blood`'s writer must be byte-exact for align-core.
7. `login_page::of_proposal` is `pub(crate)`: it can be compared only through
   `reconcile` (a locked save with a login page that becomes a new login).

### Looks wrong, for the owner (found by reading; nothing changed)

- **`UnlockedVault::cached_version` is not deterministic on a tie.** It takes
  `max_by(updated_at)` over a `HashMap`'s values. Two authenticated versions
  of one entry with the same `updated_at` (two devices editing in the same
  second) both sit in the cache after a scan, and which one `stamped` compares
  against depends on the map's random order. The stamps of the next `write`
  for that entry in the same call (a relabel, a `resolve` Update) then differ
  from run to run, and so does the record id. Not observed: derived from the
  code. A differential must expect it: have Blood count such ties and, on a
  mismatch with a tie, rerun the Rust side with a new session.
- The date guess in `reconcile` (a deletion one second after the version it
  beat is taken for a join's or a fold's) is as `reports/integration.md` R2
  describes; it is to be ported as it is. `joined_into` (D11) is not in the
  Rust and must not be added.

### Planned design (not built)

- Exports `vy_*`, stateless, each output starting with a status byte so that
  a trap's 0 cannot pass for a result; `blood_last_trap_code()` read after
  every call. One per public item: log JSON round trip, `add`, `summary`,
  `delta_for`, `fingerprint`/`len`/`version`/`batch_count`, `sketch`,
  `delta_for_sketch`, `apply`, `merge_from`, `Summary`/`Delta` pack, unpack
  and JSON, `Delta::split`, `Sketch` unpack/pack, `edit_changes`, `note_edit`,
  `proposal_key`, `names_released_site`, `accepted_entry_id`,
  `accepted_save_id`, `reconcile` (plain, copies, merging with a host
  callback), `resolve`. On an error the log is still returned: Rust leaves a
  partly changed log behind.
- Host externs: the three `Session` calls, `psl::domain_str`, the `Merge`
  callback.
- Harness `harness-sync`: own `[workspace]`, `Cargo.lock` copied from
  align-core, `vulti-core` by path to the align-core worktree, and the
  released core as `vulti-core-old = { package = "vulti-core", git = <the
  local Vulti repository>, rev = "336499a3f89d4d6bc3a84789e0e01a0dee2b19cf" }`
  as `harness/Cargo.toml` does. Devices open the vault through a 2-of-3 DKG
  and `VaultPublic::unlock`, which both cores read as JSON (the hardening's
  scratch fleet program did this; it was outside the repository and is not
  needed: its shape is described here).
- Fleet model: every key and every device's generator seeded, so an all-Rust
  fleet and a fleet with Blood devices give byte-identical histories if the
  port is right. A Blood device carries a Rust shadow (log and session); each
  step runs on both from the same generator state and compares log bytes,
  results and bytes of randomness used. End of run: the three properties and
  a digest of every device's state, compared per seed with the all-Rust run.
  Run as several processes over seed ranges.

### Next steps, in order

1. `harness-sync/Cargo.toml`, `build-blood.sh`, `build.rs` after
   `harness-seal`'s; add `"harness-sync"` to the root `exclude`.
2. Entry JSON differential against align-core (generators in
   `harness-merge/src/gen.rs`).
3. `blood/sync/vault.blood`: `clean_label`, `with_note_line`,
   `carry_password_history`, `seal_exact`'s rules, `marker`.
4. `blood/sync/log.blood`: `Batch`, `VaultLog`, `Summary`, `Delta`, `Sketch`,
   packing, `split`, `apply`, `mend`, `retire_all`; differential on these
   first (they need only verification and one signature).
5. `blood/sync/sync.blood`: `scan`, `reconcile_with`, `fold_early_logins`,
   `edits_of_released_sites`, `resolve`, the helpers; then the per-function
   differential, the ported tests (`src/sync.rs` has 2; `tests/sync.rs`,
   `sync_hardening.rs`, `sync_released.rs`, `shared_hosting.rs`, `sketch.rs`
   hold 72 more), the fleet model, the released mix, broken copies, the
   machine-code review of the added code, speed and size.

### Commands

```
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
harness-sync/sync-copies.sh --check      # from the repository root
cd blood/sync && blood check             # last result: ok: check
```

Known failing tests: none exist.
