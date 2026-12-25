# quick.rs in Blood (`blood/quick`)

EXPERIMENT. Nothing here ships and nothing is production ready; no
cryptographer has reviewed it. "The Rust" is vulti-core's `quick.rs` itself,
from git at `3f6bfc1`.

## State (2026-12-25, cloud session, Linux x86-64)

**Done**

- The harness compiles (the 9 errors were in its generators and one missing
  trait import; no comparison was changed), and the port ran against the Rust
  for the first time.
- **0 mismatches in 11,659,183 comparisons**, 11 tests at full counts, on the final
  source. The core's known-answer store is read, rewritten to the same bytes
  and opened.
- One port defect was found on the way, and fixed: Blood refused documents the
  Rust reads (below, "What differed").
- 9 deliberately broken copies, each caught; the unbroken control passes.
- 9 Blood tests pass, in the dev and the release build.
- Constant-time reading of the optimized x86-64 code: no branch, division or
  indexed load on a key, a shared secret or a slot key was found. What was not
  checked is listed.
- Wipes measured by searching memory after each call: the heap is clean; one
  fault of this package's own was fixed (slot keys left on the stack); the
  software device key and its shared secret still stay on the stack, from the
  P-256 copies.
- Speed: 1.06 to 1.22 of the Rust's time where there is a key operation.

**Open**

- The stack copies left by `blood/p256` (not this piece's folder).
- Since then `blood/sjson` itself was fixed (`reports/crypto/sjson-utf8.md`)
  and `blood/quick/sjson.blood` is a plain copy again; the full differential
  was rerun on it, 0 mismatches.
- Not done: arm64 on this source, added binary size, any timing measurement.

**For the owner** — see the section of that name. Nothing blocks.

## Differential run

| Test | Cases | Comparisons | Mismatches | What |
|---|---|---|---|---|
| `keys` | 20,000 | 100,000 | 0 | `generate` (refused blocks, streams that run dry), `from_bytes`, `to_bytes`, both forms of `public_key`, `ecdh` with good, changed and malformed peers; keys at 0, the order ± 3, all ones, wrong lengths |
| `blind_slot` | 20,000 | 20,000 | 0 | any input of 0..300 bytes, tags of 0..261 bytes, any labels (against a transcription of the private Rust function, which the store tests check against the module) |
| `characters` | 1,114,112 | 5,560,320 | 0 | every Unicode character: `is_alphanumeric`, `is_whitespace` (twice), lower case, trimming |
| `hosts` | 500,000 | 2,500,000 | 0 | `normalize_host`, `released_site`, `name_key`: names, IPv4 and IPv6 in every spelling, near misses |
| `entries` | 200,000 | 1,200,000 | 0 | `key_operations`, `find_in_entries`, `find_in_entries_ranked`, `shared_item` on 0..6 random entries |
| `rebuild_and_read` | 100,000 | 517,712 | 0 | `rebuild` or `rebuild_ranked` from the same random bytes gives the same store; then `find_with_files`, `find`, `get`, `passkeys`, `len`, reading and rewriting it, another key |
| `edits` | 25,000 | 187,785 | 0 | 1..6 of `put`, `upsert`, `upsert_edit`, `add_decoys` in a row on few sites, plaintexts at the 256-byte edge, short random streams; then reads |
| `damaged_content` | 100,000 | 390,304 | 0 | a host slot and a name slot whose plaintext is damaged BEFORE it is sealed (bytes, members, types, lists for objects, nesting around 128, length, padding); read and edited |
| `damaged_stores` | 100,000 | 400,000 | 0 | the store's JSON or its slots' hex damaged; read and edited |
| `damaged_arguments` | 200,000 | 600,000 | 0 | entries and items whose JSON is damaged |
| `platform_key` | 10,000 | 183,062 | 0 | a key outside both libraries: asked as often by both sides, equal to `key_operations`, and refusing any one operation gives the same error after the same count |

Seed `0x56512d515549434b`; a case depends on the seed and its number only, and
a failing one replays alone (the head of `tests/differential.rs` says how).
Both sides get the same random bytes and must take the same number of them.
Every Blood call is followed by a read of `blood_last_trap_code()`: no call
trapped. The raw output is `harness-quick/results/differential-full.txt`, with
how often each answer and each error came: for example in `damaged_content`
`get` read 64,334 slots and refused 35,666 as malformed; in `damaged_stores`
70,830 stores were read and 29,170 refused; `rebuild_and_read` found something
by `find_with_files` 10,059 times and by `passkeys` 5,778 times.

A second seed (`VQ_SEED=20261225`, 8% of the counts): 0 mismatches in 923,351
comparisons.

Both directions are covered by equality: the stores the two sides write are the
same bytes, and each side reads that store.

Limits of the comparison:

- The Public Suffix List is not ported: Blood asks the same `psl` crate
  through the harness.
- `blind_slot` and `name_key` are private in Rust, so those rows compare with
  transcriptions in the harness.
- `is_alphanumeric` and lower case agree for every character with rustc
  1.100.1's Unicode tables. Another compiler's tables could differ.
- When the random bytes run out Blood answers `Random`; the Rust has no such
  case, and the harness gives that code for it.

## What differed

**The port was wrong once.** In a pilot at 1% of the counts, `damaged_content`
(14 of 3,906 comparisons), `damaged_stores` (20 of 4,000) and
`damaged_arguments` (60 of 6,000) had mismatches, all of one kind: the Rust
read the document, Blood said `Malformed`. The cause is a member serde does not
know whose text (or a name inside it) is not UTF-8. `serde_json::from_slice`
only passes over it, without checking UTF-8; the copied reader `sjson.blood`
checked every text. The passkey session found the same fault at the same time
(its case 85670). The fix was its patch, unchanged, and
is now in the source, `blood/sjson`. The core reads slots from bytes, so this was a difference in
how stored data is read, though only a sealed plaintext made by something other
than the core could have it.

Nothing else differed. The assumptions the hand-off listed as doubtful (the
Unicode predicates, JSON escapes, the order of texts, empty name entries) all
held.

Two faults were in the harness, not the port: its first "too small" answer
repeated a whole rebuild, which made rebuilds look 2.25 times as slow; and the
seam's result buffer grew and left old copies of a login on the heap.

## The harness can fail

`harness-quick/broken.sh <scratch folder>` builds the copies outside the
sources and runs every test at 2% of the counts:

| Broken copy | Caught by (mismatches / comparisons) |
|---|---|
| `none`, the control | nothing: all pass |
| `dst`: hash-to-curve tag `v2` | known answers; rebuild 1,917 / 10,346; edits 2,146 / 3,801; content 5,786 / 7,810; stores 3,586 / 8,000; platform 348 / 3,676 |
| `step`: slots to a multiple of 8, not 16 | rebuild 235 / 10,346 |
| `short_blob`: a blob shorter than a tag is `Malformed`, not `Decrypt` | stores 274 / 8,000 |
| `whole_code`: a name slot's whole one-time code is not left out | content 2 / 7,810 (thin: only damage makes such a slot here) |
| `merge_passkey`: a save may go into a passkey's row | edits 5; content 5; stores 5 |
| `boundary`: one bucket too many when the plaintext fits exactly | rebuild 4; edits 41; stores 2 |
| `extra_operation`: names that have a site are derived again | rebuild 1,035 / 10,346; platform 199 / 3,676 |
| `slot_key`: a slot's key is not wiped | the wipe test |
| `utf8`: the reader before the fix | content 41; stores 42; arguments 124 / 12,000 |

## Constant time (x86-64, read with `objdump`)

Read: the release library, Blood 0.0.22, by listing each function's conditional
jumps, `div`s and indexed memory operands with the compare in front of each
(`harness-seal/tools/ct-objdump.py`, pointed at this package), then the code
itself where the operand could be secret.

| Functions | Conditional branches are on |
|---|---|
| `p256.lt`, `madd`, `msub`, `csel`, `psel`, `add`, `double`, `sswu`, `from_mont` | none |
| `p256.mmul`, `p256.mul` | loop counters; the one indexed load in each is by limb number; the table of 16 is read whole with masks |
| `p256.mpow` | bits of its exponent, always one of the three public constants |
| `p256.scalar_of`, `secret_of`, `seam.key_of` | length; the answer of `lt`; whether the key is zero (refused, as in Rust) |
| `p256.ecdh`, `encode`, `hash_to_curve`, `expand_xmd`, `reduce_wide`, `tag_of` | lengths, errors, "is the identity", the compressed form, runtime frame flags |
| `blind_z`, `blind_input`, `name_z`, `expand`, `name_slot`, `Store.seal_slot`, `xchacha.*`, and std's HKDF, HMAC, SHA-256, ChaCha20-Poly1305 | lengths, errors, CPU features, frame flags; a tag is compared whole (`ct_eq16`) and only the verdict is branched on |
| `Store.open_slot`, `unpad` | lengths, the last one of an authenticated plaintext |

The finding of `p256.md` (the range check of a secret key turned into branches
when inlined) did not come back: `lt` is a call here too, with no branch in it.
The library's 36 divisions are in the allocator, the unwinder, the number
printer, `sjson.Val.fields` (a member's place in a list) and `ipv4_number`.

Variable time, and the same kind of thing in the Rust: JSON is written and read
byte by byte, so passwords and notes branch on characters that need an escape;
`entry.put_hex` looks a passkey's private key up in a 16-byte table nibble by
nibble (Rust's `hex` crate does too); host names are parsed in the open.

Not checked: any other build, compiler version or CPU; arm64 for this source;
the `seam.raw_key` zero test, which is harness only; the arithmetic between the
branches of std's SHA-256 and ChaCha20-Poly1305 blocks (their conditional jumps
were listed: counters and lengths); timing by measurement. Blood has no constant-time
checker. This is one author's reading of one compiler's output.

## Wipes (measured)

`harness-quick/tests/wipes.rs` runs one call in a process of its own, zeroes
the buffers it lent, and searches every writable page for both halves of each
secret: the device key, the shared x-coordinate (as bytes, limbs and in
Montgomery form), the HKDF key, slot keys, a password, notes, a file key, a
passkey's private key as bytes and as hex. It keeps them masked, and checks
first that it sees a planted copy and finds nothing before the call.

| Call | Blood leaves on the stack | Rust leaves on the stack |
|---|---|---|
| `generate` | device key | not measured |
| `ecdh` | device key, z | device key, z |
| `get` | device key, z | device key |
| `find_with_files` | device key | device key |
| `passkeys` | device key, z | not measured |
| `upsert` | device key, z | device key |
| `rebuild` | device key, z | device key, z |

Nothing else is left on Blood's stack, and nothing at all on the heap. (The
Rust was searched for key material only, since the logins it returns are the
caller's. Some of its device-key copies come from handing the key over by
value in the harness.) Whether a dead copy survives a call depends on what is
written over it later, so an empty cell is this build's luck as much as a wipe.

- **Fixed here:** `Slot` was returned by value, and each return left a copy of
  the slot's key: `upsert` left the host's and the name's, `rebuild` the
  host's, where the Rust leaves none. Slots are now filled in place. No output
  changed.
- **Not fixed, in `blood/p256`:** `secret_of` returns the scalar by value, and
  `ecdh` keeps x in one stack slot and zeroes another: in the machine code
  `from_mont` writes to `rbp-0x1f8`, the wipe goes to `rbp-0xc0`. The wipe in
  the source does nothing for that copy. With a platform's key none of this
  runs: only the software key ("for tests and development only") does.

Not covered: registers; a trap, which skips every wipe; pages given back to the
system.

## Speed

Release, same call and same JSON on both sides, median of 15 runs in turns, on
a shared cloud machine (Xeon at 2.10 GHz). An earlier run gave absolute times
up to 1.5 times as long, with ratios within about 0.1 of these for the calls
that make at most two key operations.

| Microseconds per call | Blood | Rust | Blood / Rust |
|---|---|---|---|
| `blind_slot` (one key operation) | 391.7 | 321.4 | 1.22 |
| `get`, a store of 100 logins | 462.5 | 414.9 | 1.11 |
| `find` by name | 357.7 | 314.2 | 1.14 |
| `upsert` | 660.5 | 625.2 | 1.06 |
| read and write that store | 84.8 | 127.9 | 0.66 |
| `rebuild`, 10 logins | 2,661 | 2,202 | 1.21 |
| `rebuild`, 100 logins | 27,213 | 22,901 | 1.19 |
| `find_in_entries`, 100 entries | 145.8 | 218.8 | 0.67 |
| `key_operations`, 100 entries | 205.3 | 236.1 | 0.87 |
| `normalize_host` | 0.6 | 0.2 | 3.17 |

`normalize_host` includes the crossing back into Rust for the suffix list.

## For the owner (nothing was changed)

1. **Decoys can be told from real slots**, already an open question for a
   cryptographer (`reports/hardening/quick.md`): real tags are the same at
   every rebuild and decoy tags are new, and a decoy is always 296 bytes while
   a larger slot is always real. The port does what the Rust does.
2. **The Rust reads slots with text that is not UTF-8** in a member it does not
   know, and drops it. Harmless as far as seen; noted because a stricter reader
   elsewhere would disagree with it, as this port's did.
3. **A slot's hex may be in either case**: a store with upper-case blobs reads
   the same and is written back unchanged. Both sides agree.
4. **`SoftwareDeviceKey::generate` can give the scalar zero** (`from_bytes`
   refuses it; a chance of about 2^-256). Every lookup then answers `BadPoint`.
   Both sides agree.
5. Whether the software key's copies on the stack matter for the Rust: they are
   there too (table above).

## Fitness

Good enough to stand in for `quick.rs` inside the experiment. Not for anything
else: it stands on the Blood P-256 and XChaCha20-Poly1305 ports, which nobody
but their authors has read, the constant-time claim is a reading, and wipes are
not guaranteed.

## What is where

| File | What |
|---|---|
| `blood/quick/quick.blood` | errors, `Rng`, device keys, the types and their JSON, slots, `Store` |
| `blood/quick/build.blood` | what works on vault entries: `group`, `rebuild`, `find_in_entries`, `key_operations`, `shared_item` |
| `blood/quick/sites.blood` | what quick.rs calls of sites.rs, vault.rs and passkey.rs |
| `blood/quick/seam.blood` | the C exports of the harness |
| `blood/quick/quick_tests.blood` | 9 tests: quick.rs's own unit test and most of `tests/quick.rs` and `quick_items.rs` that need this module alone. Not ported: file and alternate-site tests, `Debug` output (Blood's types have none) |
| the other `.blood` files | copies, by `harness-quick/sync-copies.sh` (`--check` finds a stale one): `blood/p256` without `ecdsa` (last changed in `3cac255`), `blood/xchacha` (`6117630`), `blood/sjson`, `blood/merge/entry`, `blood/item` (`70ec577`) |
| `harness-quick/src/lib.rs` | both sides of each call, random inputs |
| `harness-quick/tests/` | `differential`, `fixtures`, `wipes` |
| `harness-quick/broken.sh`, `src/bin/bench.rs` | the broken copies, the speed table |

Choices to know: `DeviceKey` is a service and `SoftwareDeviceKey` its layer; the
Public Suffix List is a service too (`quick.sites.Psl`); randomness is a byte
stream the caller gives; what a call returns is the caller's to wipe
(`wipe_creds`, `wipe_found`). No new primitive was written, and no label,
padding, format or parameter differs from the Rust.

## Reproduce

```
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1   # Blood 0.0.22
harness-quick/sync-copies.sh --check
(cd blood/quick && blood test && blood test --release)
VQ_DYLIB=0 harness-quick/build-blood.sh          # target/m-quick/blood/libvq_quick.a
cd harness-quick
export CARGO_TARGET_DIR=../target/m-quick/cargo
cargo test --offline --locked -- --nocapture --test-threads=1     # VQ_PERCENT=5 for a quick one
./broken.sh <scratch folder>
cargo run --offline --locked --release --bin bench
```

The cdylib step of `build-blood.sh` fails on Linux, as the library needs two
functions of the harness; nothing uses it (`VQ_DYLIB=0` skips it).
