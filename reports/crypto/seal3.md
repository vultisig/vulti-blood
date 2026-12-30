# seal3.rs in Blood

EXPERIMENT. Nothing here ships, and no cryptographer has reviewed it.

## State (2026-12-25, Linux x86-64 cloud machine)

**At or below Rust's time in every operation** (0.51 to 0.59, both back ends, inputs changing every call), since the resync to the faster blood/p384 ("Resync to the faster P-384" below). Was SLOW (`reports/decisions.md`, 13).

`blood/seal3` gives the same answer as vulti-core's `seal3.rs` at `3f6bfc16` in every case tried, on two seeds, and reproduces both pins of the core that concern it.

| | result |
|---|---|
| Differential | seed `0x5653335345414c33`: 346,000 cases, 793,463 comparisons, **0 mismatches**; seed `0x2`: 346,000 cases, 793,559 comparisons, **0 mismatches** |
| Pins of the core | `hash_pins.rs` "seal3" (1,159 bytes) reproduced; `known_answers.json` `hybrid_public` made, `sealed3` opened; on both sides |
| Blood's own tests | 9 of 9, dev and `--release` |
| Broken copies | 20 built, **20 caught**; the unbroken control passes |
| Branches on secrets, x86-64 | only accept-or-refuse decisions; no address made from a secret; no division |
| Secrets left on the stack | **none found** after `public`, `seal` and `open`; after `HybridSecret.random` no whole copy but runs that give all of the scalar |
| Speed (shared cloud machine) | every operation 0.55 to 0.59 of Rust's time, built-in and clang back ends (before the resync: seal and open 1.23 to 1.30, `public` 2.84 to 2.89) |

Open:

- arm64 has not been built, read or run.
- The added binary size was not measured.

For the owner:

1. **`std.mem.volatile_zero` can be optimised away.** Written as Rust's `off_the_stack` is, the function that overwrites 96 KiB of stack vanished from the release build: call, room and zeroes. Nobody reads the room, so the optimiser dropped it, `@inline(never)` or not. HANDOFF.md says that `volatile_zero` is already volatile; for a local nobody reads afterwards it is not. Every port's wipes should be checked in the machine code for this, not only for wiping the wrong copy (decision 11). The way round it is under "Off the stack".
2. In the Rust, `HybridSecret::random` is not run under `off_the_stack`, as `public`, `seal` and `open` are, and the scalar passes through it by value. What it leaves was not seen here: the harness calls `public` straight after it, which overwrites the stack. Unchanged.
3. In the Rust, `HybridPublic`'s fields are public, so a key whose ML-KEM half never passed the modulus check could be put together by hand and sealed to. No code of the core does. In Blood the fields are private.

## Final run (2026-12-25, frozen primitives: blood/shares 08f6e04)

The last run before the freeze (decision 15). All copies from blood/shares
08f6e04 (p384 bcce485, p256 and frost 6648ead, sjson 5ef0227) and from
blood/mlkem, blood/xchacha as on main; `sync-copies.sh --check` passes.
Static archives: built-in back end `0b364525b61510b450ef9b67b1e067a7dd6fd4bc5ecce5e46b44ea2cc39cdbb5`, clang `fc63860dafff19a2690236b86789acd5f5ce9f1089eb0b1699276f3f04445290`.

- Blood tests 9 of 9, dev and `--release`.
- Differential 793,463 and 793,559 comparisons, **0 mismatches**; fixtures
  and pins 3 of 3.
- Broken copies 20 of 20 caught, control passes (its stack check too).
- Taint 37 places, 16 addresses, all in ML-KEM's `gen_matrix`, as in the
  run before; leaky copies 6 of 6 caught.
- Residue: every row the same as in the run before (nothing after
  `public`, `seal`, `open`).
- Branch budget passes, both back ends.
- Speed, inputs changing every call, Rust with LTO: 0.54 to 0.59 built-in,
  0.54 to 0.59 clang. **Done**: every operation at or below Rust's time.

## Final resync (2026-12-25, blood/shares 3743bdb)

Libraries measured and read: `--emit staticlib` both (the harness links
the static archive); sha256 of libvs3_seal3.a, built-in back end
`b13f0142c79d09bb806a320b67d576f90ecdf48033b2208edc97b6d23da2021f`, clang
`5bb0b1b9a2956f7a5fa1592bddc1e9e074670a3027803f9be71b497298e091cf`.

All copies resynced, nothing skipped: blood/shares at 3743bdb (sjson
64951c1, frost ef97bce, p256 205e282, p384 06de23b, `times_base`),
blood/mlkem and blood/xchacha as on main; `sync-copies.sh --check` passes.
`seal3.blood` unchanged since 30ac985.

- Blood tests 9 of 9, dev and `--release`.
- Differential: 793,463 comparisons (seed `0x5653335345414c33`) and
  793,559 (seed `0x2`), 346,000 cases each, **0 mismatches**, the counts
  of before; fixtures 3 of 3 (the pins).
- Broken copies 20 of 20 caught; the control passes, stack check included.
- Taint: 37 places, 16 of them addresses, all 16 in ML-KEM's `gen_matrix`
  and 5 more branches there and in `sample_ntt`: the sampling of the public
  matrix from rho, half of the public key, which blood/mlkem's own report
  accepts (`mlkem.md`, "Constant time": a coefficient is always written and
  counted if below q, so where it is written depends on the earlier ones).
  The other 16 are the accept-or-refuse answers of before. No address
  outside `gen_matrix`.
- Leaky copies: the control 32 places, the six copies 33 to 40, each
  caught. `kem_compare` was mended in `tools/leaky.py`: blood/mlkem's
  `differ` now compares 8 bytes at a time, and the old edit, on the loop
  over the bytes left over, changed nothing for a ciphertext of 1,088
  bytes.
- Residue, now counted three ways (`secrets residue`: whole copies / 8-byte
  words; the longest run of the secret in one place and how many different
  bytes of it runs of 8 or more give, Blood and Rust alike; the shared
  point of the ECDH, x and y, is among the secrets): after `public`,
  `seal` and `open` nothing of any of 8, 13 and 17 secrets on the Blood
  side; Rust leaves the recipient's scalar whole (1 copy after `public`,
  2 after `open`) and the ML-KEM seed z. After `random`, which Rust does
  not wrap in `off_the_stack` either: **no whole copy of the scalar, but
  runs of 40 bytes, and runs that give all 48 bytes of its limbs and 40 of
  its Montgomery form** (whole copies alone said 1). Rust's wrapper calls
  `public` right after, so its side shows none.
- `harness/ct/tools/branch_budget.py seal3`: passes, both back ends.
- Speed, **inputs that change every call** (64 sets, gone round), Rust with
  `lto = true` and opt-level 3 as vultisig/vulti's workspace release
  profile; Blood time / Rust time, fastest and median:

| operation | built-in back end | clang back end |
|---|---|---|
| HybridSecret::public | 0.55, 0.55 | 0.55, 0.54 |
| HybridPublic::from_bytes, to_bytes | 0.59, 0.59 | 0.58, 0.59 |
| seal, 32 B / 1 KiB / 64 KiB | 0.54 / 0.54 / 0.54 | 0.54 / 0.54 / 0.54 |
| open, 32 B / 1 KiB / 64 KiB | 0.55 / 0.55 / 0.51 | 0.55 / 0.55 / 0.55 |

## Resync to the faster P-384 (2026-12-25)

**What changed.** The P-384 copies (`shares_p384_*.blood`) follow
blood/shares at 5beed0c, that is blood/p384 at 06de23b (p384.md, "Speed
against Rust"). In `seal3.blood`, three edits, the same bytes out:

- `HybridSecret.public` and `seal` make s G and r G with
  `shares.p384.times_base` (the table of multiples of G, read whole) in
  place of `c384.times(c384.generator(), …)`;
- `scalar` and `draw` are `@inline(always)`. After the resync both were
  out of line and the scalar they give back stayed in the caller's return
  slot: one whole copy of the recipient's scalar after `open` (in the
  seam's frame, above what `overwrite` reaches) and one more after
  `random`. Inlined, `open` leaves none again and `random` one copy fewer
  than before. No wipe was moved or added (decision 11).

The other copies (ML-KEM, xchacha) were left as they were: blood/mlkem and
blood/xchacha changed on main for their own owners' speed work, so
`sync-copies.sh --check` fails on those alone, and the library was built
with the check skipped (`VS3_PKG`).

**Reruns** (built-in back end unless said):

- Blood tests 9 of 9, dev and `--release`.
- Differential: seed `0x5653335345414c33` 346,000 cases, 793,463
  comparisons; seed `0x2` 346,000 cases, 793,559 comparisons; **0
  mismatches**, the very counts of before. Fixtures 3 of 3 (pins
  "seal3", `hybrid_public`, `sealed3`).
- Broken copies: 20 of 20 caught, the control passes (with its stack
  check: nothing left by `public`, `seal`, `open`).
- Leaky copies, two new for the table: `base_index` (the row read at the
  digit) 16 places, 1 of them an address in `add_base`; `base_skip` (no
  addition for a zero digit) 16; the control 15, 0 addresses; the old four
  still caught.
- Taint: 19 places, 0 addresses, as before.
- Residue: `random` 1 whole copy (was 2); `public`, `seal`, `open` none.
- `harness/ct/tools/branch_budget.py seal3`: passes, both back ends.
  `mul` is inlined into `shared` here; its branches there were read: 3
  loop counters, 2 accept-or-refuse answers.
- Speed (load 2.6; Rust with `lto = true`, opt-level 3, as vultisig/vulti's
  workspace release profile), Blood time / Rust time, fastest and median:

| operation | built-in back end | clang back end | before |
|---|---|---|---|
| HybridSecret::public | 0.59, 0.58 | 0.58, 0.59 | 2.88 |
| HybridPublic::from_bytes, to_bytes | 0.59, 0.59 | 0.59, 0.59 | 1.29 |
| seal, 32 B / 1 KiB / 64 KiB | 0.56 / 0.56 / 0.56 | 0.56 / 0.56 / 0.55 | 1.23–1.29 |
| open, 32 B / 1 KiB / 64 KiB | 0.58 / 0.58 / 0.58 | 0.57 / 0.57 / 0.57 | 1.23–1.28 |

## What was written

| file | lines | what |
|---|---|---|
| `blood/seal3/seal3.blood` | 336 | `HybridPublic` (`to_bytes`, `from_bytes`, `same` for `==`, `show` for `Debug`), `HybridSecret` (`random`, `from_parts`, `duplicate` for `Clone`, `public`, `release` for `Drop`), `seal`, `open` |
| `blood/seal3/seam.blood` | 146 | six C functions `vs3_*` for the harness |
| `blood/seal3/seal3_tests.blood` | 247 | 9 tests |
| `blood/seal3/shares_*`, `mlkem_*`, `xchacha.blood` | | copies, by `harness/seal3/sync-copies.sh`: all of `blood/shares` as `sharing.md` says, `blood/mlkem` (all but its seam and tests), `blood/xchacha` (only `hkdf32` is used) |
| `harness/seal3/` | | the two sides, 6 differential tests, 3 fixture tests, `bench`, `secrets`, `tools/` |

No primitive was written. The cipher (ChaCha20-Poly1305, RFC 8439, zero nonce) and SHA-256 are `std.crypto`'s.

Kept exactly, each a case of its own:

- The order of the random bytes: `random` draws the ML-KEM seed (64), then the scalar; `seal` draws the scalar, then ML-KEM's `m` (32). A scalar takes 48 bytes at a time, thrown away whole when not below n **or zero**.
- The order of the refusals: `open` looks at length and version (`Malformed`), then the ephemeral point (`BadPoint`); `from_bytes` at the length, the point, then the ML-KEM key.
- `open` binds the ephemeral point to the key **as it was sent**. A blob with its point in the crate's compact form (05) is therefore refused, unlike in `seal.rs`; one that was *sealed* over the compact form opens.
- A bad ML-KEM ciphertext is not refused by ML-KEM but gives another secret (implicit rejection), and the cipher refuses.

Different from Rust:

- The caller gives the room for the output. `Room` and `NoRandom` are Blood's own errors, as in the other ports.
- A refused `open` leaves the whole room zero.
- `HybridSecret` is linear and holds its 112 bytes in one heap buffer, so moving it copies no secret.

## Off the stack

Rust runs `public`, `seal` and `open` in a function that is never inlined, then overwrites 96 KiB of stack. The port does the same: `overwrite()` fills a 96 KiB array with a zero that comes from `black_box`, reads one byte back at an index that comes from `black_box`, and the caller passes that byte to `black_box`. In the release build this is a `memset` of 98,304 bytes behind the call (read in the machine code).

This is Rust's own behaviour, not a reshaping of the port, so it does not go against decision 11. It hides what that decision is about: the wipes of values returned by value still miss, and `overwrite` clears what they leave. `HybridSecret.random`, which Rust does not wrap, shows it.

`secrets residue` fills 768 KiB of stack with a pattern, runs one call, and looks for its secrets: the scalars and shared point in three forms, the seed, pieces of the ML-KEM private key, `m`, both shared secrets, the HKDF prk and the cipher key. Whole copies / 8-byte words found:

| operation | secret | Blood: whole copies / words | Rust: whole copies / words |
|---|---|---|---|
| random | recipient's scalar, limbs | 1 / 6 | 0 / 0 |
| random | recipient's scalar, Montgomery | 1 / 12 | 0 / 0 |
| random | 8 secrets looked for; found, Blood and Rust | 2 | 0 |
| public | recipient's scalar, bytes | 0 / 0 | 1 / 6 |
| public | ML-KEM seed d | 0 / 0 | 0 / 2 |
| public | ML-KEM seed z | 0 / 0 | 1 / 4 |
| public | 8 secrets looked for; found, Blood and Rust | 0 | 3 |
| seal | 13 secrets looked for; found, Blood and Rust | 0 | 0 |
| open | recipient's scalar, bytes | 0 / 0 | 2 / 12 |
| open | ML-KEM seed d | 0 / 0 | 0 / 2 |
| open | ML-KEM seed z | 0 / 0 | 1 / 7 |
| open | 17 secrets looked for; found, Blood and Rust | 0 | 3 |

**The "none found" holds at every depth, not only within 96 KiB:** the search covers all 768 KiB, the deepest call of the Blood side uses 38 KiB, and nothing below what `overwrite` reaches (106 to 111 KiB) was touched. This is `seal3` alone, at the harness's call depth. With `overwrite` taken out (broken copy `not_off_the_stack`) the same check finds secrets again: 4 of those looked for in `public`, `seal` and `open`. The Rust side's finds may be the harness's own (its wrapper passes the parts by value), and its `random` shows none only because the wrapper calls `public` straight after. Not searched: heap, registers.

## Tests

| test | cases, each seed | comparisons, first / second seed | refused by both | mismatches |
|---|---|---|---|---|
| `random_secrets` | 20,000 | 75,966 / 76,000 | 2,017 / 2,000 | 0 / 0 |
| `public_keys` | 40,000 | 40,000 / 40,000 | 4,952 / 5,009 | 0 / 0 |
| `public_keys_read` | 90,000 | 190,238 / 190,118 | 49,595 / 49,657 | 0 / 0 |
| `seal_open_round_trips` | 50,000 | 299,259 / 299,441 | 1,692 / 1,651 | 0 / 0 |
| `mutated_blobs` | 104,000 | 104,000 / 104,000 | 95,966 / 95,971 | 0 / 0 |
| `made_by_hand` | 42,000 | 84,000 / 84,000 | 26,990 / 27,005 | 0 / 0 |

- `public_keys_read`: 15 kinds of change to a public key; what was accepted is also sealed to, one time in eight.
- `mutated_blobs`: 26 kinds of change to a blob or to what it is opened with. A refused open must leave the room zero.
- `made_by_hand`: seals put together in the harness from libcrux, `p384` and `chacha20poly1305`, whose tag is right although a part is not. **This closes a gap:** in `mutated_blobs` every damaged ML-KEM ciphertext is refused whatever the port makes of it, so a port without implicit rejection passed. Here such a ciphertext is sealed under the very secret libcrux gives for it, and must open.
- Blood cannot be skipped: the library is linked statically, and `build.rs` fails without it.

**Broken copies** (`harness/seal3/tools/broken.py`; 5% of the cases; raw: `results/broken-linux-x86_64.txt`):

| copy | what is broken | mismatches of 39,693 | fixtures failed, of 3 | Blood's tests failed, of 9 |
|---|---|---|---|---|
| `intact` | nothing (control) | 0 | 0 | 0 |
| `combiner_order` | ss before z in the HKDF input | 8,648 | 2 | 2 |
| `no_z` | the ECDH secret is left out of the key | 8,648 | 2 | 2 |
| `kem_key_unhashed` | the recipient's ML-KEM key is bound without its last 32 bytes | 8,648 | 2 | 2 |
| `reject_known` | a bad ML-KEM ciphertext keeps the secret it decrypts to (no implicit rejection) | 388 | 0 | 0 |
| `info` | the HKDF info begins "vulti/seal/v4" | 8,648 | 2 | 2 |
| `no_ss` | the ML-KEM secret is left out of the key | 8,948 | 2 | 2 |
| `ct_not_bound` | the ML-KEM ciphertext is not bound to the key | 8,948 | 2 | 2 |
| `eph_rewritten` | open binds the ephemeral point as written again, not as sent | 380 | 0 | 0 |
| `reject_other` | the implicit rejection forgets z | 300 | 0 | 0 |
| `version` | open takes any version | 315 | 0 | 1 |
| `kem_first` | from_bytes looks at the ML-KEM key before the point | 918 | 0 | 1 |
| `zero_scalar` | a drawn zero is not drawn again | 454 | 0 | 0 |
| `reduce` | a drawn scalar not below n is reduced, not thrown away | 1,057 | 0 | 0 |
| `m_first` | seal draws m before the scalar | 3,113 | 1 | 1 |
| `not_off_the_stack` | the stack is not overwritten | 0 (the stack check finds 4) | 0 | 0 |
| `point_first` | open looks at the point before the version | 116 | 0 | 0 |
| `no_modulus_check` | from_bytes takes an ML-KEM key with coefficients not below q | 1,192 | 0 | 1 |
| `zero_part` | from_parts takes the scalar zero | 86 | 0 | 1 |
| `seed_last` | HybridSecret.random draws the scalar before the seed | 1,956 | 0 | 0 |
| `nonce` | the nonce ends in 1, in seal and in open | 8,648 | 2 | 2 |

## Constant time on x86-64

**Read** (`objdump`, `harness/shares/tools/ct_x86.py`, raw `results/ct-linux-x86_64.txt`): every conditional branch of `draw`, `half`, `shared`, `cipher`, `seal_one`, `open_one`, `public_one`, the P-384 multiplication, the seam's functions that hold a secret, and ML-KEM's transforms, sampling of noise, encoding, comparison and encryption. They test loop counters, lengths, whether a step failed, runtime flags, and:

- whether a drawn scalar is below n and not zero (thrown away otherwise),
- whether a secret's scalar is in range (refused otherwise),
- whether a product is the identity (it never is),
- whether the tag was right.

`p384.add`, `double` and `lt` have no branch. There is no division. In the ML-KEM functions listed, every branch is on a loop counter, a bit width, a length or a hash state's flag. The loads and stores with an index register were counted, not read one by one; the watching below found none that depends on a secret.

**Watched** (valgrind, `tools/taint.py`, raw `results/taint-linux-x86_64.txt`): secrets marked, 5 operations, 5 plaintext lengths, 13 runs a side. Blood branches on a marked value in 19 places and makes no address from one. 16 are the answers above. 3 are ML-KEM's sampling of its public matrix: `rho` is made from the seed and then published in the key.

**That this can fail** (`tools/leaky.py`, raw `results/leaky-linux-x86_64.txt`):

| copy | change | places reported for `seal` and `open` | Blood's tests failed |
|---|---|---|---|
| `intact` | nothing (control) | 16, 0 of them addresses | 0 of 9 |
| `index` | mul reads its table at the scalar's digit | 16, 6 of them addresses | 0 of 9 |
| `skip` | mul leaves out the addition when the digit is zero | 17, 0 of them addresses | 0 of 9 |
| `kem_select` | decapsulation branches on whether the ciphertext was good | 17, 0 of them addresses | 0 of 9 |
| `kem_compare` | the comparison of the ciphertexts stops at the first difference | 25, 0 of them addresses | 0 of 9 |

**Not checked:** arm64; `std.crypto` other than by watching (and the processor's SHA instructions, which valgrind does not offer, not at all); inputs other than one per operation and length; timing itself; the places memcheck names in the Rust side, which are in the raw file and were not analysed.

## Speed

Shared cloud machine (Xeon, 4 virtual cores), release, Rust with LTO, both sides through the same byte-level wrappers, 41 batches of each in turns. libcrux uses AVX2 here. Raw: `results/bench-linux-x86_64.txt`.

Times are the fastest batch of the first run; the range is over three runs, fastest and median.

| operation | Blood µs | Rust µs | Blood time / Rust time | range |
|---|---|---|---|---|
| HybridSecret::public | 426.03 | 148.05 | 2.88 | 2.84–2.89 |
| HybridPublic::from_bytes, to_bytes | 38.54 | 29.90 | 1.29 | 1.28–1.29 |
| seal, 32 bytes | 879.79 | 683.69 | 1.29 | 1.26–1.30 |
| open, 32 bytes | 905.93 | 705.11 | 1.28 | 1.28–1.29 |
| seal, 1024 bytes | 881.22 | 683.66 | 1.29 | 1.28–1.29 |
| open, 1024 bytes | 906.68 | 706.00 | 1.28 | 1.27–1.29 |
| seal, 65536 bytes | 911.99 | 742.55 | 1.23 | 1.23–1.23 |
| open, 65536 bytes | 940.03 | 763.29 | 1.23 | 1.23–1.23 |

`public` is slowest against Rust: the `p384` crate multiplies the base point with a table made beforehand, and this multiplies it like any other point.

**Where the time goes** (callgrind, one call, instructions): the field multiplication of the P-384 copy, `p384.mmul`, is 78% of `open` and 76% of `public`; `p384.double` and `add` 9%; ML-KEM and Keccak about 5%. The rest of a first call is mostly `std.rt.pool_env_*`, the runtime reading its environment once per process, which the timings above do not see. So the gain has to come from `blood/p384`: a faster `mmul`, a squaring of its own (`fsqr` is `mmul(a, a)`), and for `public` and half of `seal` a table of the base point. Nothing in `seal3.blood` itself is worth changing for speed.

## Rerun

```sh
harness/seal3/build-blood.sh
(cd blood/seal3 && blood test && blood test --release)
cd harness/seal3 && export CARGO_TARGET_DIR=$PWD/../target/m-seal3
python3 -I tools/run.py            # all cases, first seed
python3 -I tools/run.py 0x2        # second seed
cargo build --offline --release --bins
$CARGO_TARGET_DIR/release/secrets residue
python3 tools/taint.py $CARGO_TARGET_DIR/release/secrets both      # needs valgrind
python3 -I tools/broken.py <scratch folder>
python3 tools/leaky.py <scratch folder>
$CARGO_TARGET_DIR/release/bench
```
