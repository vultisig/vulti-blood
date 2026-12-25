# The JSON reader (`blood/sjson`): speed against serde_json

EXPERIMENT. Nothing here ships and nothing is production ready. What it reads
and refuses: `sjson-utf8.md`.

## State (2026-12-25, cloud session, Linux x86-64)

- **At or under serde_json wherever a document is read and used**: 0.14 to 0.96 of
  its time. serde_json is built as Vulti ships it, with link-time optimisation.
- **Over 1.00, and why** (all below): only checking a document and using nothing
  of it, up to 1.16; a struct with a map in it from text, 1.16, which is the
  harness's map.
- The reader answers as before: **0 differences** in both seeds, 21 deliberately
  broken copies all caught, every module that has a copy from my scripts rerun.
- Every Blood build measured here is by Blood's own LLVM back end; the reader was
  not measured with clang.

**To resync by their owners** (the reader changed twice today; `64951c1` is the last):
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
