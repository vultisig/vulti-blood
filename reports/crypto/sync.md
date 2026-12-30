# sync.rs in Blood (experiment, 2026-12-25)

EXPERIMENT. Nothing here ships, none of it is production ready, and no
cryptographer has read it. Blood 0.0.22, Linux x86-64. The reference is the
real `vulti-core` at `vultisig/vulti` `3f6bfc16`.

## State

**Done**, as far as tested here, at the freeze (decision 15). No operation
takes longer than the Rust's (medians).

**Correct, as far as tested.** Every function of `sync.rs` is in Blood and
gives what the Rust gives in every comparison: **6,305,380 over two seeds, 0
mismatches**, 263,110 of them of whole reconciles and resolves; and
3,151,584 more on a third seed, with the library that clang made, 0 mismatches.
The core's own sync tests pass, 5,721 of their calls run in Blood too and
alike (532 more, on big logs, were not compared). Every pin of `hash_pins.rs`
that is sync.rs's comes out. All 124 broken copies are caught.

**Nothing of a key, a password, an agreed point or a signature's nonce was
found on Blood's stack** after a reconcile or a resolve, with either back end.
In this build the Rust leaves most of a nonce there ("For the owner" 5).

**Open**

- Frozen (decision 15): every result here is of the copies resynced to
  `blood/shares` `08f6e04`, the last before the freeze. Later improvements go
  to `reports/crypto/after-freeze.md`, not into this port.
- Not checked: listed at the end.

**For the owner:** five points, near the end.

### Which library each result is of

Always the release build as a STATIC library (`--emit staticlib`), linked into
the harness. No cdylib is built or measured here, so `BLOOD_RELEASE_CC=clang`
having no effect on a cdylib does not touch this report; the hashes show that
it did change this one.

| Library | sha256 | Results |
|---|---|---|
| Blood's own LLVM | `deaa01aee2ca4ae9d831f19d205912dceabd304e8cc611fe30d37405c68918f5` | seeds 1 and 2, pins, core tests |
| Blood's own LLVM, built in another folder | `6b4bef243110dd442d7a4edeaab164922b068e316400c71042ac5237f6cdf0e6` | residue, taint, budget, overwrite |
| clang | `58d4ea89648857de8e87be7cfc3d85823df6774c4d6a1409a5f2b2a5c0902606` | seed 3, pins, residue, taint, budget, overwrite |
| Blood's own LLVM, with the benchmark in it | `efd1ca053d6f1fc321356e2910e69d007e48ac4964ff751b4003c8f3c07d5303` | speed |

The first two are the same code: compared by objdump, with its relocations, all
2,399 functions are alike. A hash hangs on the package's folder: one `priv`
function is named after it. Each broken copy is a build of its own, by Blood's
own LLVM.

## What is where

| Path | Lines | What |
|---|---|---|
| `blood/sync/log.blood` | 701 | `Batch`, `VaultLog`, `Summary`, `Delta` and their JSON; `split`, `add`, `delta_for`, `apply`, `mend`, `merge_from`, `retire_all` |
| `blood/sync/packed.blood` | 159 | packed summaries and deltas |
| `blood/sync/sketch.blood` | 219 | `Sketch`, `fingerprint`, `delta_for_sketch` |
| `blood/sync/rules.blood` | 409 | the rules on entries alone |
| `blood/sync/reconcile.blood` | 996 | `scan`, `reconcile`, `reconcile_merging`, `reconcile_copies`, `resolve`, folds and joins |
| `blood/sync/error.blood`, `seam.blood` | 26, 372 | errors; the C function of the tests |
| `blood/sync/log_tests.blood`, `reconcile_tests.blood` | 124, 160 | 12 tests |
| `harness/sync` | about 3,300 | generators, tests, `broken.py`, `core-tests`, benchmark, `tools/` |

Every function of `sync.rs` is ported, private ones too; the `Debug` forms are
not (Blood prints none of these types). Every other file in `blood/sync` is a
copy (`harness/sync/sync-copies.sh`, `--check` run by the build):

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
| reconcile_and_resolve | 24,000 | 263,110 | 0 | the three reconciles and `resolve`, over up to three rounds |
| many_batches | 1,200 | 4,800 | 0 | `retire_all`: up to 1,030 records at once, 30 to 38 batches held |
| **all** | 509,200 | **6,305,380** | **0** | |

What the cases hold: logs with misnamed, damaged and foreign records and
batches; batches that list ids out of order, twice, or more than 1,024; entries
from small sets of ids, sites, names, passwords and dates, so that they meet;
early copies as this version and as a released one names them; hosts that the
two read differently; shared hosts; Edits, Retires, note Edits, agents' saves;
dates at the end of time; records of a later version.

**The core's own tests** (`core-tests.py`): vulti-core's test files, unchanged,
run against a `vulti_core` that is the real one, but every `reconcile` and
`resolve` in them also runs in Blood from the same bytes and must give the same.

19 files, 154 tests passed, 0 failed (2 are ignored in the core too). **5,721 calls compared, no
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
other difference is a mismatch. It mattered in 88
and 103 calls of the two seeds, and Rust gave Blood's answer every time.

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
| locked-passkey-edit-taken | reconcile_and_resolve | 3 / 19476 |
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
| blob-of-live-gone | reconcile_and_resolve | 3 / 14780 |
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
with `BLOOD_RELEASE_CC=clang`, using harness/ct's tools unchanged.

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
| entries, JSON, merge, sites as text | 464 / 37 | 472 / 37 |
| the harness and its suffix list | 117 / 15 | 115 / 16 |
| std (text, maps, copying) | 753 / 55 | 767 / 55 |
| other | 2 / 2 | 2 / 2 |

In the cryptography, the same functions with both back ends (`std.crypto`'s
AEAD, HMAC and `ct_eq` besides, on lengths and results):
`pqid.mldsa.eta_block`, `pqid.mldsa.expand_s`, `pqid.mldsa.pack_hint`, `pqid.mldsa.sample_in_ball`, `pqid.mldsa.sample_uniform4`, `pqid.mldsa.sign_mu`, `seal3.HybridSecret.from_parts`, `seal3.mlkem.sample_ntt`, `seal3.mlkem.sample_ntt4`, `seal3.open_one`, `seal3.seal_one`, `shares.c384.public`, `shares.c384.scalar`, `shares.p384.der_of_sig`, `shares.p384.der_put_int`, `shares.p384.encode`, `shares.p384.scalar_of`, `shares.p384.sig_scalars`, `shares.p384.sign_frame`, `shares.p384.sign_with`, `vault3.p384_scalar`.

Those are the ones that `vault.md`, `mldsa.md` and `linux-ct-primitives.md`
explain: whether a scalar is in range or zero, whether a point is the
identity, whether a tag was right, ML-KEM's and ML-DSA's rejection sampling, ML-DSA's accept-or-retry,
the hint and the DER form of a finished signature, lengths of what is sealed.
No other branch or address on a key was found.

`harness/ct/tools/branch_budget.py sync`: all 18 functions of P-384 in this
library are within their budget with both back ends. Not in its list, because
they are not in the library: `point_eq`, `Scalar.sub`, `Scalar.eq` (nothing in
a sync calls them).

**The stack overwrite is in the release library** (objdump, both back ends):
`seal3.overwrite` calls `memset` for 0x18000 bytes, and is called after the
seal and after the opening of every record.

## What stays in memory

`secrets residue`: 768 KiB of stack filled with a pattern, one operation, then
each secret looked for: whole copies / longest run / bytes in all. A copy left
on purpose is found, one wiped is not.

Looked for, in every row:

- `m`; `k` as bytes, as words (lowest first) and in Montgomery form; the
  scalars of the entry key and of the retire key in the same three forms; the
  ML-KEM seed, the author key, the code key, the ML-DSA seed;
- five texts of 32 bytes: a password that stays, one that lost, one taken in,
  one that waits, notes that merge.

And what each run works out, computed with the Rust crates from the log before
and after it (`derived` in `src/bin/secrets.rs`):

- the x of the point agreed for every record opened or sealed, in the three
  forms;
- for every retirement signed: ECDSA's nonce, its inverse, `r d` and
  `z + r d`, in the three forms. The nonce is checked: its point's x is `r`.

| operation | side | stack used, KiB | found |
|---|---|---|---|
| empty_log | looked for | | 19 forms of 13 secrets |
| empty_log | blood | 124 | none |
| empty_log | rust | 38 | none |
| reconcile | looked for | | 49 forms of 23 secrets |
| reconcile | blood | 203 | none |
| reconcile | rust | 156 | nonce, batch 0 (48 bytes) 0 / 35 / 35, 38 KiB down, its bytes 13..48; nonce, batch 0, Montgomery (48 bytes) 0 / 24 / 24, 37 KiB down, its bytes 24..48 |
| resolve_update | looked for | | 46 forms of 22 secrets |
| resolve_update | blood | 194 | none |
| resolve_update | rust | 146 | nonce, batch 0 (48 bytes) 0 / 35 / 35, 27 KiB down, its bytes 13..48; nonce, batch 0, Montgomery (48 bytes) 0 / 24 / 24, 27 KiB down, its bytes 24..48 |
| resolve_new | looked for | | 46 forms of 22 secrets |
| resolve_new | blood | 194 | none |
| resolve_new | rust | 146 | nonce, batch 0 (48 bytes) 0 / 35 / 35, 27 KiB down, its bytes 13..48; nonce, batch 0, Montgomery (48 bytes) 0 / 24 / 24, 27 KiB down, its bytes 24..48 |

With clang the same, 1 to 6 KiB deeper.

Making a session from its secret, which only the harness does, left the entry
key's scalar whole on the stack, in the order of its limbs. The seam now
overwrites the stack after it, as `VaultPublic.unlock` does; before that the
table had 40 of its 48 bytes after `reconcile`. (Told to the owner of
`blood/vault`, whose own check now looks for that form.)

Not looked at: the heap, registers, forms of a key other than these, ML-KEM's and
ML-DSA's own products (`mldsa.md` has those of a signature).

## Speed against Rust

One thread, 25 batches of each side in turns, load average 0.85, 0.31, 0.12 at the
start. What an operation works on is made before the clock
starts, on both sides, and what it changes is copied while the clock stands.
The benchmark is a library of its own (`run-bench.sh`). Blood's own LLVM.
The Rust is built as Vulti's release (LTO). The log: 1,500 records of 1.6 KB,
1,000 retired. The vault: 200 logins. "64 in turn": the rules on a new one of
64 random entries each time, half of them Edits as the differential makes them;
"the loop alone" reads one number of each. This showed what one entry had
hidden: `names_released_site` at 1.03, for entries that are no Edit. Its first
question is now inlined.

| Operation | Blood µs, fastest | Rust µs | ratio | Blood µs, median | Rust µs | ratio |
|---|---|---|---|---|---|---|
| VaultLog from JSON, 5 MB | 1531.52 | 1791.02 | 0.86 | 1629.91 | 1856.01 | 0.88 |
| VaultLog to JSON | 695.93 | 1971.79 | 0.35 | 716.62 | 2040.28 | 0.35 |
| add | 1.35 | 4.05 | 0.33 | 1.37 | 4.14 | 0.33 |
| summary | 18.32 | 101.44 | 0.18 | 18.67 | 103.04 | 0.18 |
| delta_for, half | 440.58 | 535.56 | 0.82 | 453.32 | 554.93 | 0.82 |
| fingerprint | 124.71 | 134.05 | 0.93 | 129.78 | 139.67 | 0.93 |
| sketch | 498.43 | 536.54 | 0.93 | 514.07 | 551.27 | 0.93 |
| Sketch::pack | 6.88 | 17.05 | 0.40 | 7.07 | 18.13 | 0.39 |
| Sketch::unpack | 12.10 | 23.43 | 0.52 | 13.06 | 24.10 | 0.54 |
| delta_for_sketch, half | 857.00 | 949.04 | 0.90 | 888.42 | 980.53 | 0.91 |
| apply, 750 records, 1 batch | 2427.02 | 17421.28 | 0.14 | 2605.35 | 18185.58 | 0.14 |
| merge_from, the same | 2440.33 | 15075.55 | 0.16 | 2741.41 | 15938.67 | 0.17 |
| Summary::pack | 45.38 | 528.83 | 0.09 | 55.72 | 557.98 | 0.10 |
| Summary::unpack | 32.66 | 212.44 | 0.15 | 40.01 | 259.75 | 0.15 |
| Delta::pack | 1162.35 | 14162.37 | 0.08 | 1185.66 | 14223.26 | 0.08 |
| Delta::unpack | 264.99 | 2214.34 | 0.12 | 278.41 | 2318.31 | 0.12 |
| Delta::split, 900 KB | 31.35 | 62.03 | 0.51 | 33.43 | 65.10 | 0.51 |
| Delta from JSON | 525.15 | 547.83 | 0.96 | 539.45 | 569.09 | 0.95 |
| Summary from JSON | 51.64 | 156.93 | 0.33 | 66.45 | 201.15 | 0.33 |
| Summary to JSON | 35.43 | 47.65 | 0.74 | 35.83 | 48.22 | 0.74 |
| Delta to JSON | 429.35 | 1083.36 | 0.40 | 439.54 | 1107.67 | 0.40 |
| len, version, batch_count | 0.0005 | 0.0010 | 0.52 | 0.0005 | 0.0010 | 0.52 |
| edit_changes | 0.0281 | 0.1705 | 0.17 | 0.0285 | 0.1758 | 0.16 |
| accepted_save_id | 0.1714 | 0.2603 | 0.66 | 0.1728 | 0.2656 | 0.65 |
| proposal_key | 0.0897 | 0.1277 | 0.70 | 0.0911 | 0.1290 | 0.71 |
| names_released_site | 0.1546 | 0.2148 | 0.72 | 0.1587 | 0.2163 | 0.73 |
| accepted_entry_id | 0.1992 | 0.2851 | 0.70 | 0.2066 | 0.3004 | 0.69 |
| note_edit | 0.0005 | 0.0012 | 0.44 | 0.0006 | 0.0012 | 0.49 |
| Changes::names | 0.0131 | 0.0390 | 0.34 | 0.0137 | 0.0401 | 0.34 |
| (the loop alone), 64 in turn | 0.0003 | 0.0006 | 0.48 | 0.0003 | 0.0006 | 0.49 |
| edit_changes, 64 in turn | 0.0031 | 0.0051 | 0.60 | 0.0032 | 0.0052 | 0.60 |
| accepted_save_id, 64 in turn | 0.2161 | 0.3141 | 0.69 | 0.2177 | 0.3196 | 0.68 |
| proposal_key, 64 in turn | 0.0743 | 0.0832 | 0.89 | 0.0754 | 0.0841 | 0.90 |
| names_released_site, 64 in turn | 0.0041 | 0.0047 | 0.87 | 0.0042 | 0.0048 | 0.87 |
| note_edit, 64 in turn | 0.0010 | 0.0014 | 0.72 | 0.0010 | 0.0014 | 0.74 |
| Changes::names, 64 in turn | 0.0126 | 0.0317 | 0.40 | 0.0129 | 0.0325 | 0.40 |
| reconcile, 200 records, a new session | 62965.51 | 115354.24 | 0.55 | 80028.23 | 144521.34 | 0.55 |
| reconcile, 200 records, all read before | 686.96 | 3204.88 | 0.21 | 874.81 | 4099.79 | 0.21 |
| reconcile, and a save that waits | 670.85 | 3234.60 | 0.21 | 681.62 | 3274.99 | 0.21 |
| reconcile_copies, all read before | 767.75 | 3460.84 | 0.22 | 859.58 | 4024.69 | 0.21 |
| reconcile_merging, all read before | 650.48 | 3222.57 | 0.20 | 703.53 | 3264.63 | 0.22 |
| resolve, Reject | 866.08 | 3725.59 | 0.23 | 898.13 | 3773.01 | 0.24 |
| resolve, AddAsNew | 1196.69 | 4148.73 | 0.29 | 1252.65 | 4251.04 | 0.29 |
| resolve, Update | 1567.53 | 5196.77 | 0.30 | 1625.19 | 5349.71 | 0.30 |

**Done for speed** (ratio of the medians, before and after): `Summary` as one
block of text for each set (`summary` 3.32 to 0.18), `Delta.retired` as a list
in order, and `delta_for` one walk along both logs (1.66 to 0.82); `split` looks
at a batch once, not at each of its retirements (1.86 to 0.51); a sketch asked
by the quotient of the hash (1.25 to 0.91); hashing from one buffer
(`fingerprint` 1.12 to 0.93). A new session's reconcile went from 1.24 to
0.55 with the P-384 that `blood/shares` took in at `5beed0c` and the
`blood/seal3` of `30ac985`. `delta_for_sketch` is
close to 1.00, and moves by a few hundredths.

**Reading JSON** went under Rust's time with `blood/sjson` `5ef0227`, which
takes 32 bytes at a time in its scan of a text (the change proposed from here,
`reports/crypto/sync/sjson-wide-scan.patch`): VaultLog from JSON 0.88, Delta from JSON 0.95.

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

5. **The Rust leaves most of the ECDSA nonce of a retirement on its stack.**
   For the owner and a cryptographer: next section.

## For the owner and a cryptographer: the nonce the Rust leaves

Measured (`secrets residue`, which gives places, never bytes; the same in all
three operations that sign a retirement, 27 to 38 KiB below the call):

- the nonce `k` as 48 bytes big-endian: its bytes 13 to 47, in one piece. That
  is its low 280 bits, `k mod 2^280`. Missing: the top 104 bits.
- its Montgomery form `M = k 2^384 mod n`, as words lowest first: bytes 24 to
  47. That is the top 192 bits of `M`.

Checked to be the nonce: the harness recomputes `k` from the signature and
the retire key (`k = (z + r d) / s`) and asserts that `k G` has `x = r`.

Why that is enough (reckoning, nothing of it was tried):

1. Write `k = h 2^280 + l`, with `l` known and `0 <= h < 2^104` (`k < n <
   2^384`). The signature `(r, s)` and the message, the batch's ids, are in the
   log, so `z` and the point `R = k G` are known (`x = r`; two choices of `y`).
2. With the first piece alone: `h (2^280 G) = R - l G`, a discrete logarithm
   with `h` in an interval of 2^104. Pollard's kangaroo takes about 2^52 group
   operations, a few days on a few cores.
3. With both pieces it takes no search: `M = h A + B mod n`, with
   `A = 2^664 mod n` and `B = l 2^384 mod n` known, and `M` lies in a known
   interval of width 2^192. Finding `h < 2^104` with `h A + B mod n` in that
   interval is a hidden-number problem in two dimensions, solved by reducing
   a 2-by-2 lattice (Lagrange's algorithm). About 2^104 2^192 / 2^384 =
   2^-88 wrong `h` are expected, so the answer is unique.
4. Then `d = (s k - z) / r mod n`: the retire key. A batch needs both its
   signatures, so forging one also takes the retire key's ML-DSA seed. That seed was
   looked for in the same rows and not found.

**It depends on the build.** `rust-nonce-residue.md` (5452d5b) found the
retirement path of vulti-core clean in two other builds, and a bare
`SigningKey::sign` leaving the whole nonce in every build: so what a longer
operation leaves of it is a matter of what runs after. Not run again here.

So the leak, where there is one, gives the P-384 half of the retirement signature, not a forged
batch by itself. Who can read a thread's dead stack: whatever runs in the
process, a crash dump, a swapped page. It comes from the `p384` crate's
signing, not from sync.rs, so every Rust caller of that signing may have it
(`vault.md` did not look for the Rust's own nonce: there it signs another
message). Blood leaves none of either form: the vault overwrites its stack.

## Run it again

    harness/sync/build-blood.sh
    python3 -I harness/sync/run-tests.py                                # the first seed
    VY_SEED=0x2025122500000002 python3 -I harness/sync/run-tests.py     # the second
    VY_BLOOD_LIB_DIR=<folder>/lib CARGO_TARGET_DIR=<another> VY_SEED=0x2025122500000003 \
        python3 -I harness/sync/run-tests.py                            # the third, on run-ct.sh's clang library
    python3 -I harness/sync/core-tests.py
    python3 -I harness/sync/broken.py <scratch folder>
    harness/sync/tools/run-ct.sh llvm <folder>; harness/sync/tools/run-ct.sh clang <folder>
    harness/sync/run-bench.sh
    (cd blood/sync && blood test && blood test --release)

One case alone: `VY_FIRST=<case> VY_CASES=1` and the test's name.

## Not checked

- arm64, or any other compiler or build than these two.
- Timing by measurement. The review is one run of each operation and a
  reading, not a proof: valgrind sees only the paths taken.
- The heap after a call, registers, forms of a secret other than those listed.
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
| `blood/sync/*.blood` (20 files) | COPIES made by `harness/sync/sync-copies.sh`, namespace `sync.*` | `blood check` says `ok: check`; no test run |
| `harness/sync/sync-copies.sh` | writes the copies; `--check` says which differ | run once, works |
| `harness/sync/login_page_patch.py` | the three changes that make the `login_page` copy align-core's | run once, output read, untested |
| `harness/sync/src`, `harness/sync/tests` | empty | not started |

Not written: `sync.blood` (the port), the vault.rs extracts, `seam.blood`, any
Blood test, the Rust harness crate, the differential, the fleet model, the
released-core mix, the constant-time review, speed and size. `harness/sync` is
not yet in the `exclude` list of the root `Cargo.toml` (it must be added when
its `Cargo.toml` is written, or the workspace glob `harness/*` picks it up).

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
  beat is taken for a join's or a fold's) is as `reports/archive/early/integration.md` R2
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
- Harness `harness/sync`: own `[workspace]`, `Cargo.lock` copied from
  align-core, `vulti-core` by path to the align-core worktree, and the
  released core as `vulti-core-old = { package = "vulti-core", git = <the
  local Vulti repository>, rev = "336499a3f89d4d6bc3a84789e0e01a0dee2b19cf" }`
  as `harness/usage/Cargo.toml` does. Devices open the vault through a 2-of-3 DKG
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

1. `harness/sync/Cargo.toml`, `build-blood.sh`, `build.rs` after
   `harness/seal`'s; add `"harness/sync"` to the root `exclude`.
2. Entry JSON differential against align-core (generators in
   `harness/merge/src/gen.rs`).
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
harness/sync/sync-copies.sh --check      # from the repository root
cd blood/sync && blood check             # last result: ok: check
```

Known failing tests: none exist.
