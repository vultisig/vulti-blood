# activity.rs and backup.rs in Blood (experiment, 2026-12-25)

## State

**Done.** Both modules are ported, and give the same answers as the Rust core
(`vultisig/vulti` at `3f6bfc1`) in every comparison of the final runs:
**4,952,190 comparisons over two seeds, 0 mismatches**. Blood also gives the two
values the core's own `hash_pins.rs` pins for the activity box. All 35 deliberately broken copies are caught.
No operation takes longer than the Rust ("Speed against Rust"). The counts are
of the rerun after the last optimisation.
Linux x86-64, Blood 0.0.22. Nothing here ships, none of it is production
ready, and no cryptographer has read it.

**Open.**
- The functions that go through `vault.rs`, `seal3.rs` and `sync.rs` are split
  (table below): their computing part is Blood, the calls into those modules
  are done by the caller. In the tests that caller is the Rust harness. Joining
  them needs those modules in Blood.
- `restore_backup` has no Blood part: it is a check and `VaultLog::merge_from`.
- Only x86-64 was run and read; nothing on arm64.

**For the owner** (nothing was changed in the Rust, nothing behaves differently here)
1. On this machine the Rust side leaves key material on the stack too: after
   the `hmac` crate is used as `activity.rs` uses it (transcribed, not the
   module itself), the 32-byte key and a keyed state were still below the
   caller. `activity.rs` wipes its own copy of the key, but does not run this
   under `seal3::off_the_stack`, as the seals are.
2. `backup_public` reads JSON from bytes, so serde_json lets through bytes that
   are not UTF-8 inside a member it does not know. Harmless as far as I can
   see; a stricter reader would differ from released versions, so Blood does
   the same.
3. Which login of a Get the decoy holds, and whether any does, shows in the
   time `record` takes, on both sides: it stops at the first match, as the Rust
   does, and the matching case copies a row instead of zeros.

## What is where

| Path | Files (lines) |
|---|---|
| `blood/actlog`, written | `activity.blood` (1066), `backup.blood` (466), `seam.blood` (514), `error.blood` (16) |
| `blood/actlog`, tests | `activity_tests.blood` (289), `backup_tests.blood` (181) |
| `harness-actlog` | both sides, the tests, `broken.py`, `tools/{ct,taint}.py`, the bench, about 2,500 lines |
| `harness-actlog/results` | `differential-full.txt`: the output of the final runs |

Copies (`harness-actlog/sync-copies.sh`; `--check` compares, and the build
runs it): `sjson` from `blood/sjson` (`09ee433`), `entry` from `blood/merge`
(`fb6745d`), `text` and `casing` from `blood/item` (`fb6745d`), `sites` from
`blood/quick` (`313b244`), `p384_{mont,params,point}` from `blood/p384`
(`030956a`). No new primitive: SHA-256 and HMAC are `std.crypto`'s.

| Rust | Blood part | Left to the caller (not in Blood) |
|---|---|---|
| `Event::new`, `line`, `newest`, `record_entry`, `read_record`, `record_device`, `is_record`, `events_of`, `logins_of`, `ActivityBox::from_bytes`/`to_bytes` | whole | nothing |
| `ActivityBox::new` | `assemble` | `HybridSecret::random` twice, 256 `seal3::seal` |
| `ActivityBox::record` | `record_plan`, `push_cell` | `HybridPublic::from_bytes`, `vault.entry()`, two `seal3::seal` |
| `ActivityBox::set_decoy` | `set_decoy_with` | `open_decoy`, `derived_key`, `decoy.entry()` |
| `ActivityBox::open` | `opened` | `open_sealed` of each half, the loop over cells |
| `add`, `add_to` | `add_plan` | `reconcile`, `seal_entry`, `log.add` |
| `keep_decoy`, `keep_decoy_with` | `keep_decoy_plan` | `open_decoy`, reconciles, `seal_entry`, `log.add` |
| `lengths`, `header_len`, `parts`, `split`, `check_blobs`, `backup_public`, `read_blobs`, `blob_bytes`, `BackupPublic::of` | whole | nothing |
| `backup_header` | `header_parts`, `frame` | `owns` before; `seal_authored` between |
| `open_backup` | `parts`, `aad`, `read_header` | `owns` and `open_authored` between |
| `restore_backup` | none | `owns`, `VaultLog::merge_from` |

The Public Suffix List is a service the harness answers from the `psl` crate.
The P-384 keys in a backup are read and written by the Blood P-384 port, not
by the harness (a change from the first design).

## Against the Rust

Every case comes from a seed and its number alone, and replays from them
(`harness-actlog/src/run.rs`). Two seeds, the same counts each:

| Test | Cases a seed | Comparisons, both seeds | Mismatches | What |
|---|---|---|---|---|
| damaged records | 100,000 | 600,000 | 0 | damaged rows and ids: `read_record`, `record_device`, `is_record` |
| decoys | 10,000 | 120,000 | 0 | `keep_decoy_with` with a real vault and decoy: both logs, byte for byte |
| logs | 100,000 | 1,200,000 | 0 | `Event::new`, `line`, `newest`, `record_entry`, `read_record`; logs of 0 to 2,000 events, clocks at 0, u64::MAX and the one-day edge |
| vaults | 100,000 | 800,000 | 0 | `events_of`, `logins_of`, and `add_to` with a real session; 0 to 2,000 entries |
| box bytes | 20,000 | 40,000 | 0 | `from_bytes`, `to_bytes` |
| new boxes | 200 | 400 | 0 | `ActivityBox::new`, whole boxes |
| many records | 40 | 80 | 0 | one box through up to 300 `record`s, 13,092 in all: every cell pushed out more than twice |
| opened boxes | 400 | 38,243 | 0 | `open` by the real and the decoy session, 128 cells each |
| set_decoy and record | 40,000 | 240,000 | 0 | `set_decoy` twice, `record`: whole boxes; about 8,350 events a seed too long for a cell |
| damaged headers | 100,000 | 200,000 | 0 | damaged header JSON, sealed as the vault would |
| damaged publics | 200,000 | 400,000 | 0 | `backup_public`: damaged JSON, DER, points, bytes that are not UTF-8 |
| files | 100,000 | 600,000 | 0 | `header_len`, `read_blobs`, `split` |
| round trips | 50,000 | 713,467 | 0 | `backup_header`, `open_backup`, `backup_public`, `split`; another vault, changed, cut |

How the private steps are done without touching the Rust:
- `VaultPublic::create` draws the vault secret as its generator's first 32
  bytes, so the harness derives the entry and author keys itself. That is
  TRANSCRIBED from `vault3.rs`, as are `seal_authored`, `open_authored` and
  `derived_key` from `vault.rs`. The entry key is checked against the vault's
  own; the author key by the results (marks, copy ids and tags would differ).
- Where Rust seals, the harness seals Blood's plaintext from the same random
  bytes in Rust's order, so whole boxes, logs and backup heads are compared,
  ciphertext included. Equal heads mean each side reads the other's.
- `Event`s cross as JSON rows, entries as serde's JSON.

**Mismatches found on the way, both fixed.**
- A real one, in Blood: 29 of 200,000 damaged public parts were taken by Blood
  and refused by Rust (a byte that is no UTF-8 between the two halves of a
  surrogate pair, in a member's name). It was in this package's own way round
  the old JSON reader, which is gone: the shared reader now does it. The Blood
  test for it stays.
- One in the harness: comparing the decoy's log after a reconcile, where two
  versions dated the same are settled by hash. It now compares the logs' bytes.

**Can the harness fail?** `harness-actlog/broken.py` builds deliberately broken
copies outside the repo and runs the test that should catch each, at 5 % of
the counts:

| Broken | Caught by | Mismatches / cases |
|---|---|---|
| ids-descending | logs | 5,097 / 5,000 |
| last-of-one-id-stays | logs | 2,182 / 5,000 |
| last-of-the-same-stays | logs | 3,217 / 5,000 |
| same-but-for-the-count | logs | 1,517 / 5,000 |
| id-by-eight-bytes | logs | 3,911 / 5,000 |
| ahead-comes-first | logs | 3,061 / 5,000 |
| late-control-characters-stay | logs | 4,450 / 5,000 |
| delete-is-plain | logs | 8 / 5,000 |
| ring-stands-still | set_decoy_and_record | 2,000 / 2,000 |
| ring-one-short | many_records | 6 / 10 |
| half-of-the-ring | many_records | 10 / 10 |
| one-mark-not-looked-at | set_decoy_and_record | 1 / 2,000 |
| filler-without-salt | set_decoy_and_record | 4,000 / 2,000 |
| a-day-less-a-second | logs | 80 / 5,000 |
| one-space-short | logs | 4,991 / 5,000 |
| clip-goes-on | logs | 987 / 5,000 |
| row-not-clipped | damaged_records | 275 / 5,000 |
| plus-refused | damaged_records | 405 / 5,000 |
| first-record-kept | vaults | 2,570 / 5,000 |
| date-not-past-old | vaults | 488 / 5,000 |
| copy-label | decoys | 388 / 500 |
| box-event-comes-back | decoys | 246 / 500 |
| marks-after-dedupe | set_decoy_and_record | 22 / 2,000 |
| mark-by-host | set_decoy_and_record | 1,787 / 2,000 |
| name-not-halved | set_decoy_and_record | 401 / 2,000 |
| in-decoy-kept | opened_boxes | 126 / 20 |
| aad-without-version | round_trips | 3,512 / 2,500 |
| empty-batches-written | round_trips | 639 / 2,500 |
| small-hex-key | round_trips | 4,005 / 2,500 |
| blob-twice | round_trips | 51 / 2,500 |
| blobs-before-keys | damaged_headers | 182 / 5,000 |
| utf8-always-checked | damaged_publics | 520 / 10,000 |
| compressed-key-refused | damaged_publics | 204 / 10,000 |
| left-over-taken | files | 655 / 5,000 |
| head-one-short | files | 149 / 5,000 |

`name-not-halved` was NOT caught at first: random events were almost never too
long for a cell. The test now makes such events. `one-mark-not-looked-at` is
caught by a single case at this scale, at 5 % of the counts.

**Bytes or text.** serde_json's `from_slice` passes over ill-formed UTF-8 in a
member it does not know; `from_str` never sees any. As in the Rust, a box's row
and `backup_public` use `Doc.parse` (bytes), a record's notes and a backup's
header `Doc.parse_text` (text). The differential cannot tell the two apart for
the last pair, since the Rust only ever has a `String` there; for the header a
Blood test does.

**`VB_REQUIRE_BLOOD`** was not set in the runs before the resync and was set in
the rerun. It changes nothing here: this harness links the Blood library
statically, never reads the variable, and has no path that skips.

**Blood's own tests:** 24, all passing: the Rust modules' tests that need no
vault, and the limits and orders the source states.

Not tested: a log near the 256 MiB limit (only `lengths` at the limit, with
the numbers), `Backup.blob_bytes` past u64 (Blood traps, a Rust release build
wraps; an opened backup cannot reach it), clocks and devices beyond the
generators' ranges, more than one thread in one call.

## Constant time (x86-64 machine code, `objdump`)

Read with `harness-actlog/tools/ct.py`, which lists each conditional branch
with its comparison, division, indexed access and call; a person decides what
is secret. Secrets here: the logins' passwords (`mark`), the filler seed
(`set_decoy_with`), the key of the copies' ids (`copy_tag`, `copy_id`,
`is_copy`). Backups hold none: a log is ciphertext and signatures.

- `mark`, `copy_tag`, `copy_id`: branches only on lengths, on whether a text
  is stored in place, and on the hash's "already wiped" flag. No division, no
  indexed access. A password's LENGTH does show in the time, as in the Rust.
- `std.crypto`'s SHA-256 (SHA-NI and scalar code), `HmacSha256.new`, `finish`
  and `update`: branches on lengths, loop counts and CPU features only.
- `has_mark`: all 64 marks are looked at for one login by xor and or, and only
  the end result is tested. Which login matched is not hidden (item 3).
- **Watched** with valgrind (`tools/taint.py`: passwords and both keys marked
  secret; `record`, `set_decoy`, `keep_decoy`), after the optimisations. What
  branches: whether a login matched, and what that decides; the order of the
  marks in `put_mark`; whether an id is a copy; and the seam's own UTF-8 check.
  No address depends on a secret.
- NOT constant time: `put_mark` finds a mark's place by comparing, as the
  Rust's `BTreeSet` does. Marks are written to the box in the clear. `is_copy`
  stops at an id's first character that is not hex. Sites and names go through
  ordinary text code. An empty password is skipped.
- Not checked: the AVX2 SHA-256 code, arm64, any other build or CPU, and
  anything by measurement (no timing test was run).

## Wipes

- The hash states are wiped in the code that was built (calls seen at the end
  of `mark` and `copy_tag`). The seam wipes
  the logins and entries it read. The two keys are the caller's to wipe.
- What stays on the stack was looked for (`tests/residue.rs`: 512 KiB below
  the caller, 16-byte pieces, after painting it):

| After | the key | padded, inner / outer | hash state, inner / outer |
|---|---|---|---|
| Blood `set_decoy_with` | 0 | 0 / 0 | 0 / 0 (2 / 2 before the optimisations) |
| Blood `keep_decoy_plan` | 0 | 0 / 0 | 0 / 0 |
| the Rust `hmac` crate, one use | **2** | 0 / 0 | **2 / 0** |

  A keyed state is as good as the key for making the HMAC. The zeros mean "not found there after this build's run", not
  "wiped": later calls may have written over them. (A run of an earlier build
  showed the crate's outer state instead of its inner one.) Registers, the
  heap and traps (which skip `defer`) were not checked.

## Speed against Rust

One thread, a shared cloud machine (Intel Xeon 2.30 GHz, 4 cores), load 1 to
1.7, nothing else of mine running. Blood and Rust alternate, 31 of each; the
ratio is the median of the 31. Three such runs: the middle one, and the range.

`harness-actlog/src/bin/bench.rs` compiles the core's own `activity.rs` and
`backup.rs` as they are, with stand-ins for what Blood leaves to its caller (no
seal, no key derived, no reconcile), so both sides do the same work. Inputs are
read once, outside the loop. "Before" was run earlier, and the machine was up to
twice as slow in the last runs: compare the ratios, not the microseconds.

| Operation | Rust µs | Blood before µs | Blood now µs | Ratio before | Ratio now | Ratio now, clang |
|---|---|---|---|---|---|---|
| `Event::new` | 0.497 | 0.210 | 0.108 | 0.57 | 0.21 (0.19 to 0.24) | 0.20 (0.20 to 0.25) |
| `Event::line`, 18 events | 0.841 | 0.235 | 0.365 | 0.42 | 0.43 (0.38 to 0.44) | 0.42 (0.41 to 0.42) |
| `newest`, 35 events | 8.953 | 8.311 | 3.564 | 1.41 | 0.41 (0.38 to 0.42) | 0.39 (0.38 to 0.41) |
| `newest`, 300 events | 116.818 | 172.870 | 41.515 | 1.70 | 0.36 (0.35 to 0.37) | 0.36 (0.36 to 0.37) |
| `newest`, 2,000 events | 811.162 | 1491.025 | 558.587 | 2.09 | 0.70 (0.67 to 0.70) | 0.73 (0.67 to 0.73) |
| `record_entry`, 35 events | 103.800 | 85.588 | 66.131 | 0.75 | 0.64 (0.58 to 0.65) | 0.66 (0.60 to 0.67) |
| `record_entry`, 300 events | 2409.097 | 1681.049 | 1582.845 | 0.81 | 0.65 (0.63 to 0.69) | 0.65 (0.64 to 0.71) |
| `read_record` | 15.771 | 22.870 | 10.076 | 1.45 | 0.65 (0.64 to 0.67) | 0.64 (0.63 to 0.72) |
| `record_device` | 0.005 | 0.009 | 0.004 | 2.22 | 0.78 (0.74 to 0.79) | 0.64 (0.57 to 0.75) |
| `events_of`, 3 records | 74.679 | 118.003 | 41.460 | 1.35 | 0.56 (0.54 to 0.57) | 0.54 (0.54 to 0.59) |
| `logins_of`, 203 entries | 13.084 | 7.209 | 10.796 | 0.81 | 0.83 (0.80 to 0.83) | 0.80 (0.71 to 0.87) |
| `add_to`, 3 records, 2 events | 1438.381 | 1365.685 | 976.112 | 0.79 | 0.69 (0.63 to 0.70) | 0.71 (0.65 to 0.72) |
| `keep_decoy_with`, 3 and 2 records | 3773.198 | 3928.534 | 2669.004 | 0.80 | 0.71 (0.64 to 0.71) | 0.72 (0.69 to 0.72) |
| `ActivityBox::from_bytes`, `to_bytes` | 23.653 | 175.276 | 15.465 | 7.23 | 0.65 (0.60 to 0.71) | 0.69 (0.60 to 0.72) |
| `ActivityBox::new` without its seals | 31.321 | 174.937 | 24.858 | 4.52 | 0.81 (0.68 to 0.89) | 0.88 (0.75 to 0.88) |
| `ActivityBox::record`, 3 logins | 1.975 | 87.505 | 1.759 | 39.96 | 0.88 (0.88 to 0.89) | 0.90 (0.90 to 0.91) |
| `ActivityBox::set_decoy`, 10 logins | 21.958 | 39.380 | 16.747 | 1.60 | 0.77 (0.69 to 0.78) | 0.87 (0.82 to 0.88) |
| `ActivityBox::open` without its seals | 75.902 | 96.806 | 44.086 | 1.30 | 0.59 (0.58 to 0.60) | 0.60 (0.60 to 0.62) |
| `header_len` | 0.001 | 0.003 | 0.001 | 1.68 | 0.90 (0.87 to 1.01) | 0.89 (0.89 to 0.90) |
| `split` | 0.003 | 0.004 | 0.002 | 2.18 | 0.93 (0.87 to 0.94) | 0.94 (0.94 to 0.94) |
| `backup_public` | 1.984 | 1.070 | 0.738 | 0.44 | 0.37 (0.36 to 0.37) | 0.38 (0.38 to 0.38) |
| `backup_header` without its seal, 200 records | 325.503 | 140.013 | 131.819 | 0.31 | 0.38 (0.31 to 0.44) | 0.41 (0.40 to 0.48) |
| `open_backup` without its seal, 200 records | 150.767 | 139.269 | 95.662 | 0.56 | 0.63 (0.59 to 0.68) | 0.64 (0.60 to 0.65) |
| `read_blobs`, one of 4 MiB | 4389.761 | 3286.318 | 4336.244 | 0.97 | 1.00 (0.99 to 1.01) | 0.99 (0.95 to 1.00) |

**What was done.** The first bench hid most of this behind the JSON the harness
crosses in.
- The box's cells are a ring. Every `record` had moved 361 KB. `to_bytes`
  now makes a copy, as Rust's does; boxes are copied in blocks.
- `newest` and all that use it sort small keys instead of filling two trees with
  copies of texts.
- An event's texts are cut straight out of the JSON, and plain ASCII is
  recognised eight bytes at a time.
- `set_decoy` keeps the HMAC state of the seed and the salt instead of making it
  for every filler mark; a mark's place is found by halving.

**Nothing is over 1.00.** `read_blobs` is at it (0.99 to 1.01): 99.6 % of its
instructions are `std.crypto`'s SHA-256.

**`header_len` and `split` were never slow; the bench was.** It gave 1.31 and
1.10. Both sides already ran 100,000 calls inside one function, so the library
boundary was not it. Blood's loop sat in one very large function, which kept
its running count in memory; adding to it there took longer than the call. In
a loop of its own (`len_many`, `split_many` in the seam), and with the very
same loop on Rust's side, they come out as in the table.

**Which back end.** "Ratio now" is Blood's built-in LLVM, what a release build
uses; all tests, the residue check and the machine code read are of it. The
last column is the same source built with `BLOOD_RELEASE_CC=clang` (18). The
taint check was run on both and names the same branches in the same functions,
and no address. Also with clang, one seed: 2,476,151 comparisons, 0
mismatches, both pins; 35 of 35 broken copies caught; the residue check finds
nothing after `set_decoy_with` and `keep_decoy_plan` (`p384` at `030956a`).

**Rerun after the last change**, and after taking the faster `blood/p384`: both seeds, 4,952,190 comparisons, 0
mismatches; 35 of 35 broken copies; the pins; the taint check; the residue check,
which finds less than before.

The release static library is 2,271,780 bytes with its runtime and the copies;
what a program links of it was not measured.

## Blood notes

- `copy` and `clone` are reserved method names (`Event.dup`); a closure cannot
  be stored in a variable; `catch` cannot bind one error type of several by
  name, so its variants are listed.

## Commands

```
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
(cd blood/actlog && blood check && blood test)
harness-actlog/build-blood.sh
cd harness-actlog
cargo test --profile diff -- --nocapture --test-threads=1          # VA_SEED, VA_PERCENT, VA_FIRST, VA_CASES
python3 -I broken.py <scratch folder outside the repo>
cargo run --release --bin bench
objdump -dr --no-show-raw-insn ../target/m-actlog/blood/libva_actlog.a > dis.txt
python3 -I tools/ct.py dis.txt mark copy_tag
```
(The first build fetches the crates and vulti-core.)
