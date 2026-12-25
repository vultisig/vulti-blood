# The JSON reader (`blood/sjson`): speed against serde_json

EXPERIMENT. Nothing here ships and nothing is production ready. What it reads
and refuses: `sjson-utf8.md`.

## State (2026-12-25, cloud session, Linux x86-64): SLOW, in the rows named here

- **At or under serde_json wherever a document is read and used**, 0.14 to 0.94 of its time by
  clang; by Blood's built-in back end one row is over: 500 numbers read out, 1.02. serde_json is built as
  Vulti ships it, with link-time optimisation.
- **Over 1.00, and why** (all below): only checking a document and using nothing
  of it, up to 1.20; a struct with a map in it, 1.01 to 1.07 from bytes and 1.14 to 1.20 from text, which is
  the harness's map.
- The reader answers as before: **0 differences** in both seeds, 21 deliberately
  broken copies all caught, every module that has a copy from my scripts rerun.
- Correction: the tables below were labelled "Blood's own LLVM". They are of a `cdylib`, which
  on Linux is always compiled by clang. Both back ends are in the next section.
- Long texts with escapes, 1.86 before, and texts of 3 KB in documents of megabytes, 1.05 to 1.25
  in `blood/sync`, are under 1.00 since 2026-12-25, 16:00 UTC (next section).

## Long texts (2026-12-25, 16:00 UTC)

Two sessions found rows over Rust's time that mine did not have: `item` reading a 70 KB ID full of escapes,
and `sync` reading records of 3 KB. The benchmark has such rows now, and takes 16 documents of each kind in
turns, so that the processor cannot learn one by heart.

- clang: `--emit cdylib`, sha256 `b2653fe29b7b` (before: `e1a09214b1a6`)
- built-in: `--emit staticlib`, linked by `scripts/builtin-lib.sh`, sha256 `7a5e480b0ea1`

Microseconds, medians of 31 runs in turns, and the ratio to serde_json beside it; load 2 to 3.

| Read from bytes | serde_json | clang before | clang now | built-in now |
|---|--:|--:|--:|--:|
| a note of 60 KB, escapes in each line, all of it out | 41.9 | 76.7, 1.86 | 36.6, **0.87** | 35.9, **0.87** |
| the same, only checked | 25.0 | 31.1, 1.24 | 19.6, 0.78 | 19.2, 0.77 |
| a note of 60 KB, mostly escapes, all of it out | 119 | 191, 1.63 | 76.2, 0.64 | 77.5, 0.64 |
| the same, only checked | 69.6 | 110, 1.51 | 29.7, 0.43 | 29.3, 0.42 |
| 200 texts of 3 KB, all of them out | 218 | 127, 0.65 | 107, 0.49 | 97.7, 0.46 |
| a quick store, 100 slots of hex, only checked | 11.6 | 10.2, 0.89 | 7.0, 0.60 | 7.0, 0.61 |
| 100 texts with escapes, all of them out | 10.6 | 8.8, 0.83 | 7.8, 0.74 | 7.8, 0.73 |
| 100 logins, all of them out | 157 | 48.4, 0.31 | 50.4, 0.32 | 47.5, 0.30 |
| 500 numbers, all of them out | 16.3 | 15.2, 0.93 | 15.2, 0.93 | 16.5, **1.02** |
| one login, only checked | 0.20 | 0.23, 1.12 | 0.23, 1.12 | 0.23, 1.18 |
| 100 logins, spaced, only checked | 23.9 | 28.4, 1.20 | 28.5, 1.19 | 28.3, 1.20 |

No row there was before got slower by more than the noise, 2 to 4%.

**In the modules that had the rows** (scratch copies with this reader; ratio of medians, each range over 4 runs
of each back end, `item` over 2; `sync` static archives, clang `5a0c32d7f54a`, built-in `58d72a171d15`):

| | with the old reader | now |
|---|---|---|
| `sync`, `VaultLog` from JSON, 5 MB, built-in and clang | 1.04 to 1.08 | 0.83 to 0.89 |
| `sync`, `Delta` from JSON, 2.4 MB | 1.18 to 1.25 | 0.91 to 1.00 |
| `item`, read a large ID (`0715bc153fa5` clang, `2250425975bc` built-in) | 1.25, 1.28 (clang) | 0.68 to 0.78 |

`Delta` is close: one run of eight gave 1.00 (583 against 582 us). `item`, **written**, a large ID is
1.17 to 1.22 by clang and 1.02 built-in; that is its writer and not this file.

What was done:

1. **All escapes of 64 bytes from one look.** Reader and copier went from each escape to the next, and where
   that is cannot be foretold: one wrong guess each. One subtraction on the bits of the backslashes now tells
   which of them begin an escape, runs of them included.
2. **Texts are copied out 32 or 64 bytes at a time**, a two-byte escape by a table. The block is first made as
   long as the text, and what was written past the end is cleared at once.
3. **32 bytes at a time after a text's first 64**: the patch of the `sync` session, as it was.
4. **A document over 256 KB is looked at for UTF-8 text by text**, not first as a whole: that read all of it
   once more, from slow memory. A text of plain ASCII needs no look of its own.

Not done: **the second look at a text's UTF-8 when it becomes a `str`** (`Val.own`). Blood's std has no
function that makes a `str` of bytes it does not check; `Bytes.into_str`, `std.text.from_utf8` and
`push_utf8` all do. It was not what made the 1.86: that row makes no `str`. Tried and thrown away: a check of
UTF-8 for each text by `std.bytes.is_valid_utf8_range`, which made 200 texts of 3 KB half as slow again
(`is_valid_utf8` of the slice is quick).

**Checks**, on the final source:

- `blood test` 10 of 10. `harness-sjson` with seeds 1 and 20261225, on the clang and the built-in library, and
  on one that takes *every* document for a long one (`AT_ONCE` 0): 0 differences.
- New tests: every escape, sound or not, after 0 to 135 bytes and before 0 to 200 (3,540,896 documents);
  1,000,000 texts of runs of escapes and backslashes; 50,000 documents of 270 KB. The search for secrets left
  in memory has a text long enough for the new code: nothing left, on or off the stack, 140 calls.
- 37 broken copies caught, 17 of them new or rewritten for this code; the control passes. Two more were
  tried that nothing can see from outside (said in `tools/broken.py`).
- The modules with a copy from my scripts, `quick` and `helpers/agent` (100,000 sessions a seed) rerun with both
  seeds, 0 mismatches; `share` and `device` on both back ends.

**To resync by their owners** (the last change is that of 16:00 UTC; it is speed alone):
`actlog` (`harness-actlog/sync-copies.sh`), `passkey`, `shares`, `sync`, `vault` and any
other package with a copy (their harness's `sync-copies.sh`). Done here: `merge`, `health`, `item`,
`csv`, `totp`, `code_import`, `helpers/agent`, `share`, `device`, `quick`.

## Speed against Rust

Microseconds a call, the fastest of five benchmark runs of 31 medians each, in turns, through
one C signature; a 4-core shared cloud machine (Xeon 2.10 GHz). The
machine changes speed by up to 2 for seconds at a time: both sides move alike.
"Before" is the same operation at `003cf5c`, in one run and against serde_json without link-time
optimisation, so compare the Blood columns only.

| Read and used, all of it written out | Blood before | Blood | serde_json | Ratio |
|---|--:|--:|--:|--:|
| one login, a `Value` | 1.60 (1) | 0.62 | 1.57 | 0.39 |
| 100 logins, a `Value` | 143.5 (1) | 56.2 | 180.6 | 0.31 |
| the same, spaced | 159.8 (1) | 62.2 | 178.7 | 0.35 |
| a quick store, 100 slots of hex | 66.8 (1) | 20.0 | 45.3 | 0.44 |
| 500 numbers | 51.1 (1) | 17.1 | 18.1 | 0.94 |
| 100 texts with escapes | 31.2 (1) | 9.9 | 10.2 | 0.96 |
| 100 texts not in ASCII | 13.5 (1) | 2.8 | 7.7 | 0.36 |
| a struct, from bytes / from text | | 0.46 / 0.44 | 0.63 / 0.55 | 0.73 / 0.80 |
| a struct with a map of three in it, from bytes / from text | 1.61 / 1.60 (1) | 1.06 / 1.06 | 1.07 / 0.91 | 0.99 / **1.16** |

| Read alone: `Doc.parse` (bytes), `Doc.parse_text` | Blood before | Blood | serde_json's `Value` | Ratio | serde_json, only checked (2) | Ratio |
|---|--:|--:|--:|--:|--:|--:|
| one login | 0.25, 0.26 | 0.26, 0.26 | 1.15, 0.98 | 0.23, 0.27 | 0.26, 0.26 | **1.12**, 1.00 |
| 100 logins | 22.1, 22.9 | 22.9, 22.8 | 158, 140 | 0.14, 0.16 | 23.1, 25.4 | 0.99, 0.90 |
| the same, spaced | 31.4, 35.0 | 32.1, 32.2 | 164, 145 | 0.19, 0.22 | 27.8, 29.5 | **1.16, 1.09** |
| a quick store | 7.0, 8.0 | 9.8, 9.8 | 40.5, 36.6 | 0.24, 0.27 | 12.2, 14.2 | 0.81, 0.69 |
| 500 numbers | 7.1, 7.2 | 4.5, 4.5 | 15.0, 14.9 | 0.30, 0.30 | 6.0, 6.0 | 0.76, 0.75 |
| 100 texts with escapes | 2.9, 3.0 | 3.3, 3.3 | 10.5, 8.0 | 0.31, 0.42 | 3.1, 3.2 | **1.07, 1.02** |
| 100 texts not in ASCII | 4.1, 4.5 | 1.3, 1.3 | 7.9, 7.8 | 0.16, 0.16 | 1.2, 3.5 | **1.09**, 0.36 |

1. Through the seam as it was, which read each text in three ways and compared
   them: much of the difference is the harness's. The benchmark has calls of its own now.
2. `IgnoredAny`. It keeps nothing, and from bytes it does not look at the UTF-8 of a text;
   `Doc.parse` notes where every value lies and which text cannot be used. No module
   uses the reader for that.

- **The struct with a map:** without the map the same struct takes 0.73 and 0.80. The rest is
  the harness: a `std.BTreeMap` of names, each copied to a block of its own and wiped. In the
  modules, reading is part of these: `quick` reading and writing a store 0.54 to 0.57,
  finding in 100 entries 0.62 to 0.73.
- `Doc.parse` of a store of hex and of escaped texts got slower than it was (7.0 to 9.8, 2.9
  to 3.3): it looks at the whole document's UTF-8 first.

## What was done

1. `Val.text` wiped its whole room, as long as the document, for each text with an escape. It
   wipes what was written, which is all there is. The whole block is wiped at the end, as before.
2. Numbers: powers of ten from a table instead of from text; no division per digit;
   digits passed eight at once; whether there is an exponent is noted in reading.
3. UTF-8 is looked at once, over the whole document. If it is good, texts need only
   their quotes, escapes and control characters found, sixteen bytes at once.
4. The open list's kind and count are kept at hand; a struct's members are compared
   in place; a room takes its block when the first text with an escape comes.

## Checked after the last change

- `harness-sjson`, seeds 1 and 20261225: 7 tests pass each, 0 differences. Two tests are
  new: numbers of up to 340 digits (1,000,000), and every byte at every place of texts of
  up to 40 bytes, plain, after a backslash and in `\\u` (1,334,784 comparisons).
- `harness-sjson/tools/broken.py`: 21 copies with one thing wrong, all caught; the
  control passes. The second new test was written because two of them were not.
- The search of memory for escaped secrets passes, `Room` included. What it cannot see:
  whether the room is wiped between two texts of one call.
- The modules: `reports/crypto/linux-all-modules.md`'s counts again, 0 mismatches.
- The package is only for the harness, so the benchmark's calls are in it; no copy has them.

Not checked: arm64 and a Mac; constant time, which the reader never had (nor has serde_json).

    scripts/build-blood.sh sjson
    cargo test --offline --locked --release -p vb-sjson
    cargo run --offline --locked --release -p vb-sjson --bin bench
    harness-sjson/tools/broken.py OUT
