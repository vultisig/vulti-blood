# activity.rs and backup.rs in Blood (experiment, 2026-12-25)

## State

**Done.** Both modules are ported, and give the same answers as the Rust core
(`vultisig/vulti` at `3f6bfc1`) in every comparison of the final runs:
**4,952,190 comparisons over two seeds, 0 mismatches**. Blood also gives the two
values the core's own `hash_pins.rs` pins for the activity box. All 35 deliberately broken copies are caught.
No operation takes longer than the Rust ("Speed against Rust"). The counts are
of the rerun on the final copies of the shared code.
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
runs it): `sjson` from `blood/sjson` (`64951c1`), `entry` from `blood/merge`
(`a1c96fa`), `text` and `casing` from `blood/item` (`4549046`, `fb6745d`), `sites`
from `blood/quick` (`3a6ade5`), `p384_{mont,params,point}` from `blood/p384`
(`06de23b`). No new primitive: SHA-256 and HMAC are `std.crypto`'s.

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
  the caller, 8 bytes or more in a row, after painting it).

Whole copies / longest run / different bytes, of 32, of each form:

| After | the key | padded, inner | padded, outer | hash state, inner | hash state, outer |
|---|---|---|---|---|---|
| Blood `set_decoy_with` | 0 | 0 | 0 | **1 / 32 / 32** | **1 / 32 / 32** |
| Blood `keep_decoy_plan` | 0 | 0 | 0 | 0 | 0 |
| the Rust `hmac` crate, one use | 0 | 0 | 0 / 8 / 8 | 0 | 0 / 24 / 24 |

  The same with both back ends. **Both keyed states stay after `set_decoy_with`**, and
  a keyed state is as good as the key for making the HMAC. The earlier report had
  0 there: it was measured on a library with the bench's loops in it, which changed
  what is inlined. The code wipes the state it holds (`defer keyed.wipe()`); what is
  left is most likely the slot `std.crypto.HmacSha256.new` returned it in (not traced in the
  machine code). Not reshaped (decision 11).
  The zeros mean "not found there after this build's run", not "wiped": later calls may
  have written over them, and what the Rust crate leaves moved between builds too.
  Registers, the heap and traps (which skip `defer`) were not checked.

## Speed against Rust

One thread, a shared cloud machine (Intel Xeon 2.30 GHz, 4 cores), load 1 to
1.7, nothing else of mine running. Blood and Rust alternate, 31 of each; the
ratio is the median of the 31. Three such runs: the middle one, and the range.

`harness-actlog/src/bin/bench.rs` compiles the core's own `activity.rs` and
`backup.rs` as they are, with stand-ins for what Blood leaves to its caller (no
seal, no key derived, no reconcile), so both sides do the same work. Inputs are
read once, outside the loop: eight sets of them, one a round in turn. The ratios
before the optimisations are in this file's history.

| Operation | Rust µs | Blood µs | Blood / Rust, built-in | clang |
|---|--:|--:|--:|--:|
| `Event::new` | 0.393 | 0.072 | 0.20 (0.20 to 0.22) | 0.21 (0.19 to 0.24) |
| `Event::line`, 18 events | 0.601 | 0.255 | 0.43 (0.40 to 0.44) | 0.42 (0.41 to 0.43) |
| `newest`, 35 events | 6.488 | 2.337 | 0.40 (0.39 to 0.42) | 0.40 (0.40 to 0.41) |
| `newest`, 300 events | 115.082 | 40.596 | 0.35 (0.34 to 0.36) | 0.36 (0.36 to 0.37) |
| `newest`, 2,000 events | 891.147 | 592.323 | 0.67 (0.66 to 0.69) | 0.68 (0.67 to 0.72) |
| `record_entry`, 35 events | 84.813 | 57.346 | 0.68 (0.66 to 0.71) | 0.69 (0.66 to 0.73) |
| `record_entry`, 300 events | 1565.849 | 1198.519 | 0.74 (0.73 to 0.77) | 0.75 (0.75 to 0.80) |
| `read_record` | 12.492 | 7.816 | 0.65 (0.58 to 0.67) | 0.65 (0.64 to 0.66) |
| `record_device` | 0.002 | 0.002 | 0.77 (0.73 to 0.79) | 0.75 (0.62 to 0.77) |
| `events_of`, 3 records | 59.576 | 33.010 | 0.55 (0.54 to 0.56) | 0.54 (0.52 to 0.54) |
| `logins_of`, 203 entries | 8.606 | 5.614 | 0.65 (0.65 to 0.70) | 0.67 (0.66 to 0.71) |
| `add_to`, 3 records, 2 events | 1303.046 | 1032.934 | 0.77 (0.76 to 0.79) | 0.76 (0.73 to 0.80) |
| `keep_decoy_with`, 3 and 2 records | 4423.795 | 3503.795 | 0.76 (0.76 to 0.80) | 0.77 (0.73 to 0.82) |
| `ActivityBox::from_bytes`, `to_bytes` | 24.506 | 16.890 | 0.70 (0.68 to 0.71) | 0.65 (0.58 to 0.66) |
| `ActivityBox::new` without its seals | 30.695 | 24.191 | 0.78 (0.78 to 0.79) | 0.76 (0.60 to 0.78) |
| `ActivityBox::record`, 3 logins | 1.614 | 1.156 | 0.71 (0.70 to 0.72) | 0.69 (0.67 to 0.72) |
| `ActivityBox::set_decoy`, 10 logins | 17.794 | 11.841 | 0.67 (0.66 to 0.69) | 0.80 (0.77 to 0.81) |
| `ActivityBox::open` without its seals | 50.567 | 29.115 | 0.59 (0.58 to 0.59) | 0.59 (0.58 to 0.60) |
| `header_len` | 0.001 | 0.001 | 0.90 (0.90 to 0.90) | 0.90 (0.89 to 0.90) |
| `split` | 0.001 | 0.001 | 0.91 (0.91 to 0.94) | 0.91 (0.86 to 0.94) |
| `backup_public` | 1.705 | 0.535 | 0.34 (0.34 to 0.35) | 0.34 (0.33 to 0.35) |
| `backup_header` without its seal, 200 records | 354.149 | 122.729 | 0.35 (0.32 to 0.43) | 0.33 (0.30 to 0.34) |
| `open_backup` without its seal, 200 records | 154.302 | 121.157 | 0.77 (0.69 to 0.83) | 0.79 (0.78 to 0.80) |
| `read_blobs`, one of 4 MiB | 3769.208 | 3874.556 | 1.00 (0.99 to 1.02) | 1.02 (0.95 to 1.03) |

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

**Nothing is over 1.00** but `read_blobs`, which is at it (0.99 to 1.02; clang 0.95 to 1.03):
99.6 % of its instructions are `std.crypto`'s SHA-256.

**`header_len` and `split` were never slow; the bench was.** It gave 1.31 and
1.10. Both sides already ran 100,000 calls inside one function, so the library
boundary was not it. Blood's loop sat in one very large function, which kept
its running count in memory; adding to it there took longer than the call. In
a loop of its own (`len_many`, `split_many` in `bench.blood`), and with the very
same loop on Rust's side, they come out as in the table.

**Libraries** (all `--emit staticlib`, linked into the harness; the first 16 digits of
each one's SHA-256): built-in LLVM `447c4d8afd118b3a`, clang 18.1.3 (`BLOOD_RELEASE_CC=clang`)
`bf4002e15c852e30`; with the bench's loops, for the timing alone, `60adb7ee33fb599a` and
`d659bcde8c4c8ce7`. The loops are not in the checked libraries any more
(`harness-actlog/bench/bench.blood`).

**The final run**, on the copies above: both seeds, 4,952,190 comparisons, 0
mismatches; clang, one seed, 2,476,151, 0 mismatches; both pins; 35 of 35 broken copies
caught; the taint check names the same branches in the same functions with both back
ends, and no address; the residue check, above.

The release static library is 2,218,970 bytes with its runtime and the copies;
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
VA_BENCH=1 ../harness-actlog/build-blood.sh     # the library with the bench's loops, apart
VA_BLOOD_LIB_DIR=$PWD/../target/m-actlog/blood-bench cargo run --release --features bench --bin bench
objdump -dr --no-show-raw-insn ../target/m-actlog/blood/libva_actlog.a > dis.txt
python3 -I tools/ct.py dis.txt mark copy_tag
```
(The first build fetches the crates and vulti-core.)
