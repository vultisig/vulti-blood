# activity.rs and backup.rs in Blood (experiment, 2026-12-25)

## State

**Done.** Both modules are ported, and give the same answers as the Rust core
(`vultisig/vulti` at `3f6bfc1`) in every comparison of the final runs:
**4,952,110 comparisons over two seeds, 0 mismatches**. Blood also gives the two
values the core's own `hash_pins.rs` pins for the activity box. All 24 deliberately broken copies
are caught, one of them only after a gap in the tests was closed.
These are the counts of the rerun after the shared JSON reader changed
(`sjson-utf8.md`, `09ee433`); the runs before it gave the same totals.
Linux x86-64, Blood 0.0.22. Nothing here ships, none of it is production
ready, and no cryptographer has read it.

**Open.**
- The functions that go through `vault.rs`, `seal3.rs` and `sync.rs` are split
  (table below): their computing part is Blood, the calls into those modules
  are done by the caller. In the tests that caller is the Rust harness. Joining
  them needs those modules in Blood.
- `restore_backup` has no Blood part: it is a check and `VaultLog::merge_from`.
- `set_decoy_with` leaves two keyed hash states on the dead stack (below).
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
| `blood/actlog`, written | `activity.blood` (937), `backup.blood` (463), `seam.blood` (385), `error.blood` (16) |
| `blood/actlog`, tests | `activity_tests.blood` (274), `backup_tests.blood` (181) |
| `harness-actlog` | `lib.rs` (297), `gen.rs` (269), `run.rs` (124), `bench.rs` (102), `activity.rs` (190), `boxes.rs` (218), `backup.rs` (488), `pins.rs` (63), `residue.rs` (116), `broken.py` (63), `ct.py` (40) |
| `harness-actlog/results` | `differential-full.txt`: the output of the final runs |

Copies (`harness-actlog/sync-copies.sh`; `--check` compares, and the build
runs it): `sjson` from `blood/sjson` (`09ee433`), `entry` from `blood/merge`
(`fb6745d`), `text` and `casing` from `blood/item` (`fb6745d`), `sites` from
`blood/quick` (`313b244`), `p384_{mont,params,point}` from `blood/p384`
(`0badd23`). No new primitive: SHA-256 and HMAC are `std.crypto`'s.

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
| id-not-taken-by-dropped | logs | 375 / 5,000 |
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
| name-not-halved | set_decoy_and_record | 401 / 2,000 |

`name-not-halved` was NOT caught at first: random events were almost never too
long for a cell. The test now makes such events, and was run again in full.

**Bytes or text.** serde_json's `from_slice` passes over ill-formed UTF-8 in a
member it does not know; `from_str` never sees any. As in the Rust, a box's row
and `backup_public` use `Doc.parse` (bytes), a record's notes and a backup's
header `Doc.parse_text` (text). The differential cannot tell the two apart for
the last pair, since the Rust only ever has a `String` there; for the header a
Blood test does.

**`VB_REQUIRE_BLOOD`** was not set in the runs before the resync and was set in
the rerun. It changes nothing here: this harness links the Blood library
statically, never reads the variable, and has no path that skips.

**Blood's own tests:** 23, all passing: the Rust modules' tests that need no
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
- `ct_eq_fixed`: no early exit; it compiles to a xor-and-or loop. All 64 marks
  are looked at for one login. Which login matched is not hidden (item 3).
- NOT constant time: `put_mark` compares and sorts marks byte by byte, as the
  Rust's `BTreeSet` does. Marks are written to the box in the clear. `is_copy`
  stops at an id's first character that is not hex. Sites and names go through
  ordinary text code. An empty password is skipped.
- Not checked: the AVX2 SHA-256 code, arm64, any other build or CPU, and
  anything by measurement (no timing test was run).

## Wipes

- The hash states are wiped in the code that was built (calls seen at the end
  of `mark` and `copy_tag`, and in `set_decoy_with`'s loop). The seam wipes
  the logins and entries it read. The two keys are the caller's to wipe.
- What stays on the stack was looked for (`tests/residue.rs`: 512 KiB below
  the caller, 16-byte pieces, after painting it):

| After | the key | padded, inner / outer | hash state, inner / outer |
|---|---|---|---|
| Blood `set_decoy_with` | 0 | 0 / 0 | **2 / 2** |
| Blood `keep_decoy_plan` | 0 | 0 / 0 | 0 / 0 |
| the Rust `hmac` crate, one use | **2** | 0 / 0 | **2 / 0** |

  A keyed state is as good as the key for making the HMAC. Blood's come from
  `HmacSha256.new` in std, which wipes its padded block but not the two states
  it moves out. The zeros mean "not found there after this build's run", not
  "wiped": later calls may have written over them. (A run of an earlier build
  showed the crate's outer state instead of its inner one.) Registers, the
  heap and traps (which skip `defer`) were not checked.

## Speed

One thread, median of 15 runs, on a shared cloud machine (Intel Xeon 2.30 GHz,
4 cores) with nothing else of mine running. Times moved by up to half between
runs there, on both sides; the ratios less. Both columns include reading and
writing the JSON the call crosses in.

| Work | Blood | Rust | Blood / Rust |
|---|---|---|---|
| newest of 35 events | 21.4 µs | 16.9 µs | 1.27 |
| record_entry of 35 events | 136.5 µs | 191.1 µs | 0.71 |
| newest of 2000 events | 3769.7 µs | 2128.2 µs | 1.77 |
| record_entry of 2000 events | 5853.1 µs | 5823.6 µs | 1.01 |
| events_of 3 records | 53.9 µs | 23.9 µs | 2.26 |
| from_bytes and to_bytes of a box | 203.0 µs | 27.3 µs | 7.44 |
| read the log, write the header's JSON | 1499.4 µs | 1891.8 µs | 0.79 |
| backup_public | 1.7 µs | 4.1 µs | 0.42 |
| read_blobs of one of 16 MiB | 15250.5 µs | 14374.6 µs | 1.06 |

The log is 2,035,026 bytes of JSON; there Blood also reads and writes the
vault's public part, and Rust only the log.

The release static library is 2,162,290 bytes with its runtime and the copies;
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
