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
- Speed: 0.15 to 0.88 of the Rust's time where there is a key operation, 0.50 to 0.98 for
  the site rules. **Two operations of a few nanoseconds are over 1.00** ("Speed against Rust").

**Open**

- The stack copies left by `blood/p256` (not this piece's folder).
- Since then `blood/sjson` itself was fixed (`reports/crypto/sjson-utf8.md`)
  and `blood/quick/sjson.blood` is a plain copy again; the full differential
  was rerun on it, 0 mismatches.
- Not done: arm64 on this source, added binary size, any measurement of timing leaks.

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

(As it was before the faster P-256; now: "Residue, three ways", below.)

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

## Speed against Rust

Release builds with link-time optimisation on the Rust side, the same call and the same
JSON on both, 15 or 31 runs in turns, a shared 4-core cloud machine (Xeon at 2.10 GHz),
nothing else of mine running. "Before" is this port before the speed work of 2026-12-25.

| Microseconds per call | Blood before | Blood | Rust | Ratio, own back end | Ratio, clang |
|---|--:|--:|--:|--:|--:|
| `blind_slot` (one key operation) | 266.2 | 163.0 | 209.6 | 0.78 | 0.78 |
| `get`, a store of 100 logins | 329.7 | 234.8 | 271.5 | 0.86 | 0.88 |
| `find` by name | 331.2 | 230.6 | 271.9 | 0.85 | 0.87 |
| `find_with_files` | | 239.1 | 273.1 | 0.88 | |
| `put` | | 263.2 | 368.0 | 0.72 | |
| `upsert` | 622.8 | 432.5 | 592.6 | 0.73 | 0.78 |
| `upsert_edit` | | 436.3 | 595.6 | 0.73 | |
| `passkeys`, a store of 10 | | 172.8 | 222.8 | 0.78 | |
| `add_decoys`, 10 | | 98.4 | 174.2 | 0.56 | |
| read and write that store | 91.2 | 92.5 | 163.7 | 0.57 | 0.73 |
| `rebuild`, 10 logins | 2,698 | 1,676 | 2,191 | 0.77 | 0.80 |
| `rebuild`, 100 logins | 26,721 | 16,845 | 22,400 | 0.75 | 0.80 |
| `rebuild_ranked`, 10 logins | | 1,679 | 2,196 | 0.76 | |
| `find_in_entries`, 100 entries | 123.9 | 125.5 | 203.0 | 0.62 | 0.67 |
| `find_in_entries_ranked`, 100 entries | | 125.1 | 200.0 | 0.63 | |
| `key_operations`, 100 entries | 218.7 | 184.8 | 224.4 | 0.82 | 0.86 |
| `SoftwareDeviceKey`: public key | | 25.4 | 168.0 | 0.15 | |
| `SoftwareDeviceKey`: `ecdh` | | 136.0 | 168.7 | 0.81 | |

What is too short to time through the harness's buffers loops inside the library
(`harness-quick/bench-hosts.sh`, a library of its own). Nanoseconds a host, the crossing
into Rust for the Public Suffix List included on Blood's side:

| | Blood before | Blood | Rust | Ratio |
|---|--:|--:|--:|--:|
| `normalize_host`: sites | 215 | 124 | 141 | 0.88 |
| the same: shared hosting | 205 | 118 | 121 | 0.98 |
| the same: names alone, IPv4, IPv6, no hosts | 101, 204, 395, 84 | 50, 94, 130, 33 | 57, 189, 181, 42 | 0.87, 0.50, 0.72, 0.79 |
| `released_site`: all six kinds | 84 to 272 | 32 to 129 | 42 to 179 | 0.70 to 0.93 |
| `site_of_login`: all six kinds | 103 to 295 | 37 to 133 | 49 to 195 | 0.51 to 0.96 |
| `clean_alt_hosts`: all six kinds | 106 to 332 | 37 to 158 | 52 to 217 | 0.52 to 0.98 |
| `shared_item`, read and written | | 898 | 962 | 0.93 |
| `SoftwareDeviceKey`: `generate` | | 10 | 7 | **1.49** |
| `SoftwareDeviceKey`: `from_bytes`, `to_bytes` | | 19 | 7 | **2.61** |

**Over 1.00:** the last two, by 3 and 12 ns a key. I first took it for the wipes; without
them it is the same. Without the check that the key is in range `from_bytes` takes 13 ns:
that check is P-256's `lt`, which is never inlined and hidden from the optimiser so that it
stays constant time. The rest is copies of 32 bytes. Nothing was changed for it: rows under
about 20 ns are taken as at the call floor and left (decision 15).

**What was done.** The faster `blood/p256` (`c3b4847`) and `blood/xchacha` copied in, which is
all of the gain where there is a key operation: the profile had it there and nowhere in this
package. The site rules: one look at each byte says which steps can change anything, a refusal
copies nothing, a short name takes no block, addresses need no vectors. The JSON reader (`sjson.md`).

**Rerun after the last change:** 0 mismatches in 11,659,183 comparisons and, from seed
20261225, in 11,659,154; the core's known answers; 9 Blood tests; the wipes. The 17 broken copies,
8 of them new and of the site rules, were all caught on the resynced P-256, before the JSON
reader's last change.

**Resynced again, 2026-12-25, 16:00 UTC**: `blood/p256` of `205e282`, `merge`, `item`, the site text and the last
JSON reader. `build-blood.sh` runs the check for stale copies now, which it never did: four were.

- Static archives: built-in `a072f015a0ce`, clang `343b9e364909`.
- 0 mismatches with both seeds, 11,659,183 and 11,659,154 comparisons of the 11 tests; all 17 broken copies caught;
  9 Blood tests pass.
- Speed as in the tables above, both back ends: `blind_slot` 0.79, `get` 0.86 and 0.91, `upsert` 0.76 and 0.77,
  `rebuild` of 100 logins 0.78, `ecdh` 0.80 and 0.79. `shared_item` and the two shortest key calls are over
  1.00 when timed through the harness's buffers; the tables have them timed in loops of their own.
- The branch budget passes on both. `seam.vq_key` has 37 conditional branches with clang where it had 34: the
  three new ones were read, and test the runtime's own flag word, not a key.
- **The device key's residue is as in the next table**: a whole copy after `generate` and after `ecdh`. The new
  P-256 has `scalar_into` and `secret_into`, which leave less. This port does not call them: ports are
  not reshaped for wipes (decision 11).

**Residue, three ways** (whole copies / longest run / different bytes in all, of 32; on the stack;
the heap is clean):

| Call | Device key, bytes | Device key, limbs | Shared x-coordinate | With the old P-256 |
|---|---|---|---|---|
| `generate` | 2 / 32 / 32 | 1 / 32 / 32 | | the same |
| `ecdh` | 1 / 32 / 32 | 1 / 32 / 32 | Montgomery form 1 / 32 / 32 | the plain limbs too, a whole copy |
| `get`, `passkeys`, `rebuild` | 1 / 32 / 32 | 0 / 8 / 8 | **none** | plain limbs 1 / 32 / 32, Montgomery 0 / 8 / 8 |
| `find_with_files` | 1 / 32 / 32 | 0 / 8 / 8 | none | key limbs 0 / 15 / 31 |
| `upsert` | 1 / 32 / 32 | 0 / 8 / 8 | **none** | key limbs 0 / 15 / 23, x 0 / 8 / 8 in both forms |

The Rust leaves two whole copies of the key and one of its limbs in each call measured. No
slot key, HKDF key, password, note, file key or passkey was found after any call of Blood.

**Constant time.** `harness-quick/tools/taint.sh` marks the device key as unknown and has
valgrind report what depends on it, in `vq_key`'s four operations and `blind_slot`, with
Blood's own back end and with clang: 14 places each, all of them accepting or refusing a key or a result
(`scalar_of`, `secret_of`, `ecdh` and `encode` for the point at infinity, and the harness's seam);
no address. A copy whose `csel` branches gives thousands. Not done: the
stores' operations under it, plain x86-64 without newer instructions, arm64.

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
