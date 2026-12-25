# pq_identity.rs in Blood, against the Rust module

EXPERIMENT, 2026-12-25. Nothing here ships; no existing code, format or
parameter was changed.

## Speed against Rust (Linux x86-64, later on 2026-12-25)

**State:** nothing is over 1.00. `public()` 0.72, signing 0.92, verifying 0.69.

`blood/pqid` is resynced to the ML-DSA of `145d845`; nothing else in it changed.
The first table is of the resync to `adfa52f` earlier in the day. 4-core Xeon at 2.10 GHz (a shared cloud machine), release, `lto = true`
on the Rust side, `VQ_RUNS=25`, three passes, own back end and clang in turn;
microseconds, median pass:

| Operation | Rust | Blood before | after | ratio | with `BLOOD_RELEASE_CC=clang` |
|---|---|---|---|---|---|
| `public()` | 81.7 | 1.44 of Rust | 86.8 | **1.06** (1.05-1.10) | 1.07 (1.07-1.08) |
| `sign`, 64-byte message | 293.9 | 1.83 of Rust | 299.7 | **1.01** (0.99-1.02) | 0.95 (0.94-0.97) |
| `verify` | 85.4 | 1.13 of Rust | 59.3 | 0.70 (0.69-0.71) | 0.70 |

With `145d845` (static archives; built-in `452a75d9580d`, clang `1052a5550f67`), three passes:

| Operation | Rust | built-in | ratio | clang | ratio |
|---|---|---|---|---|---|
| `public()` | 76.4 to 80.1 | 54.9 to 57.9 | 0.72 | 54.3 to 77.4 | 0.71 to 0.77 |
| `sign`, 64-byte message | 268 to 282 | 246 to 267 | 0.91 to 0.95 | 234 to 313 | 0.84 to 0.88 |
| `verify` | 77.3 to 82.8 | 53.3 to 56.0 | 0.68 to 0.69 | 51.5 to 74.7 | 0.67 to 0.72 |

**Why `public()` was 1.06 before.** On this machine `harness-mldsa`'s own
benchmark gives key generation alone 84.3 against 81.5 us, 1.03, where
`reports/crypto/mldsa.md` has 0.68. Called from C with the same seed every time
it takes 58-59 us, with another seed each time 82: `eta_block` has a branch for
each half-byte of the stream, taken 9 times in 16 as the seed has it. Repeating
one seed lets the processor learn the pattern. A real key is made from a seed
seen once, so the slower figure is the honest one.

`reports/crypto/mldsa-eta-block.patch` was a tried cure for the owner of
`blood/mldsa`, who has taken it with changes (`145d845`, mldsa.md): the block's half-bytes are always written and
only counted when kept, as `take_block` already does for the matrix. The branch on a secret-derived half-byte becomes an address that depends on how
many were thrown away before it; the owner found that the old code already wrote
to such an address, and that both show what every implementation does.

Reruns on the copy of `145d845`:

- Differential, 748,298 comparisons each: seed 0, seed 20261225 (`VQ_SEED`, new:
  other cases in every test) and the clang build with seed 0: 0 mismatches.
  Known answers pass. `blood test` 9 of 9.
- Broken copies A to E, now a script (`harness-pqid/broken.sh`) at 5% of the
  counts: all five caught, and the unchanged control passes.
- Taint, `harness-pqid/src/bin/secrets.rs` under valgrind, both back ends: the
  places are in `eta_block` and `expand_s`, `sample_uniform4` (public rho), `sample_in_ball`
  (the challenge) and the signing loop, which is inlined into
  `PqIdentity.sign_in`: 26 places there. These are the places
  `reports/crypto/mldsa.md` accepts. None is the wrapper's own. The new machine
  code of the wrapper was not read again on x86-64.
- Residue on the stack, both back ends: of the seed, rho', K, s1 (packed and as
  coefficients), the randomness and rho'' nothing is left after `public` or four
  signatures: 0 whole copies, longest run 0, 0 bytes in all. The Rust leaves
  whole copies of K, rho', rho'', the randomness and s1 (the standard's names;
  for the owner). Registers and the heap were not searched.

## Result

The whole module was ported and it agrees with the Rust
`vulti_core::pq_identity` (align-core at 3f6bfc1, read through a path
dependency, not written) on every case tried:

| What | Cases | Mismatches |
|---|---|---|
| Random seeds: `public()` byte-identical; `generate` holds the same seed and leaves its input zero; on every 16th a clone outlives its original, the debug text and `==` agree | 20,000 (148,750 comparisons) | 0 |
| `sign` under `vulti/id/v3` with supplied randomness: signature byte-identical, then each side verifies the other's, and both refuse it under the other context | 20,000 (220,000 comparisons) | 0 |
| `sign_in` under `vulti/retire/v3`: the same | 20,000 (220,000 comparisons) | 0 |
| `sign_in` under any context: 0..255 bytes identical; longer ones `DeviceKey` on both sides with the same text | 5,000 (1,000 long; 50,000 comparisons) | 0 |
| Changed signature, message, key or context, through `verify` and `verify_in`: same accept or reject, same error kind | 50,000 (100,000 comparisons) | 0 |
| Wrong lengths: seeds of 0..200 bytes and longer, keys of 0..40 and 1900..2000 bytes and others, signatures of every length 0..3500 and longer | 3,861 (9,548 comparisons) | 0 |
| Known answers (three rows, both contexts), asserted against the Rust module and against Blood | 3 | 0 |

No Blood call trapped. Speed then was 1.3x to 1.5x the Rust module's time. Making
the key pair again from the seed is about a quarter of every signature.

Fitness: good enough to stand in for `pq_identity.rs` **inside the
experiment**. Not production: it rests on blood/mldsa, which nobody but its
author has read, and its constant-time claim is a reading of machine code.

## What the Rust module is (read, not changed)

`crates/vulti-core/src/pq_identity.rs`, 121 lines, no unit tests of its own.
A key is its 32-byte seed (`PqIdentity`, wiped on drop, `Clone`); `public()`
and every signature make the ML-DSA-65 key pair again from the seed;
`sign`/`sign_in` draw 32 bytes from the caller's `rng` and wipe them;
`PqPublic` is 1952 bytes with `from_bytes`, `==`, a `Debug` that shows eight
bytes, `verify` (context `vulti/id/v3`, any failure `HandshakeFailed`) and
`verify_in` (any context, any failure `BadRetirement`, a signature of the
wrong length included). Wrong-length seed or key: `Malformed`. A signing
failure: `DeviceKey("ML-DSA signing failed")`, which in practice means a
context over 255 bytes.

Callers read for the shapes: `pairing.rs` (`generate`, `pq()?.public()`,
`sign(&signed, rng)`, `PqPublic::from_bytes` then `verify`, `!=` on pins),
`vault3.rs` (`from_seed(hkdf32(..))`, `RETIRE_CONTEXT`), `vault.rs`
(`sign_in(RETIRE_CONTEXT, ..)`, `from_bytes` of decoded hex), `sync.rs`
(`verify_in(RETIRE_CONTEXT, ..)`).

## What was written

`blood/pqid/`:

| File | Lines | Contents |
|---|---|---|
| `pqid.blood` | 174 | The port: `PqIdentity` (`generate`, `from_seed`, `from_slice`, `seed`, `duplicate`, `release`, `public`, `sign`, `sign_in`), `PqPublic` (`from_bytes`, `show`, `verify`, `verify_in`, `==`), `Error`, the three lengths |
| `seam.blood` | 156 | C exports for the harness |
| `pqid_tests.blood` | 287 | 9 tests |
| `mldsa_params/field/poly/mldsa.blood` | 1,019 | COPIES of blood/mldsa under namespace `pqid.mldsa` |
| `sync-mldsa.sh` | 26 | Makes the copies; `--check` says whether they are stale |

blood/mldsa was not edited. Its four source files (not its tests or seam)
are copied with one header line added and `namespace mldsa` rewritten; to
re-sync run `blood/pqid/sync-mldsa.sh`. `harness-pqid/build-blood.sh` runs
the `--check` and refuses a stale copy.

`harness-pqid/` (standalone crate, own `[workspace]`, `cargo --offline`,
lock file cut from align-core's `Cargo.lock`, every crate at Vulti's
version): `src/lib.rs` 368, `tests/differential.rs` 398, `tests/vectors.rs`
49, `src/bin/bench.rs` 95, three size programs, `build-blood.sh`, `build.rs`.
`"harness-pqid"` was added to the `exclude` list of the root `Cargo.toml`
(the one allowed edit to an existing file).

### How each Rust item is carried

| Rust | Blood | Note |
|---|---|---|
| `PqIdentity { seed: [u8; 32] }`, `Drop` wipes | `linear struct PqIdentity { seed: Vec<u8> }`, `release` wipes then frees | Linear: the compiler refuses code that lets a key go without `release`, on every exit including `?`. It did refuse five of my first tests for exactly that |
| `Clone` | `duplicate()` | |
| `generate(rng)` | `generate(mut random: [u8; 32])` | The 32 bytes are the caller's and are zero afterwards |
| `from_seed`, `from_slice`, `seed()` | the same | `from_slice`: `.Malformed` unless 32 bytes |
| `public()` | the same | Key pair made again; the expanded signing key wiped |
| `sign(msg, rng)`, `sign_in(ctx, msg, rng)` | `sign(msg, mut rnd)`, `sign_in(ctx, msg, mut rnd)` → `[u8; 3309]` | `rnd` is the caller's and is zero afterwards, on failure too (the Rust draws `r` and zeroizes it). `.DeviceKey` on failure; the text is `SIGNING_FAILED` |
| `PqPublic(pub [u8; 1952])`, `Clone`, `Eq` | `struct PqPublic { pub bytes }`, `@derive(Eq)` | |
| `Debug` | `show()` → 26 ASCII bytes | `PqPublic(` + 16 hex digits + `)` |
| `from_bytes`, `verify`, `verify_in` | the same | Same three error kinds, same precedence |

Differences from the Rust, all on the safe side and all stated in the
source: (1) the expanded signing key (4032 bytes) is wiped after `public()`
and after signing; the Rust leaves libcrux's unwiped, as its own comment
says. (2) `generate` wipes the random bytes it was handed. (3) Key
generation cannot fail in either language; the Blood has an `assert false`
on the impossible branch (three fixed lengths).

## Tests

Blood package, `blood test`: 9 of 9 pass (also `--release`, `--asan`,
`--guard`).

The Rust module has no unit tests. The Rust test that exercises it directly,
`an_ml_dsa_signature_is_bound_to_vulti` in `tests/pairing_v3.rs`, is ported
as the first Blood test (with `OsRng` replaced by fixed bytes). The
neighbouring `libcrux_ml_dsa_agrees_with_an_independent_implementation` was
not ported: it compares two Rust crates, and RustCrypto `ml-dsa` is not
linked here. The other eight tests: lengths against the ML-DSA underneath;
wrong-length seed and key are `.Malformed`; `sign` equals `sign_in` under
`vulti/id/v3`, the two contexts are told apart with each its own error, one
bit of signature or key is refused; signatures of six wrong lengths;
context of 255 bytes works and 256 is `.DeviceKey` / `.BadRetirement`, with
the randomness wiped on that way out; randomness zero after `generate` and
`sign`, a duplicate outlives its original; the debug text; three known
answers (SHA3-256 digests of key and signature, which
`harness-pqid/tests/vectors.rs` asserts against the Rust module itself; row
0's key is the IETF LAMPS example key).

Differential harness, `cargo test --offline` in `harness-pqid`: 8 tests, all
pass, 37 to 49 s. The table at the top. Seeds are fixed and every case has
its own generator, so a failing case replays alone. The Rust side is called
with an `rng` that hands out exactly the supplied bytes and counts them: it
draws 32 per `generate` and per signature (also when signing fails on a long
context), and none when the seed is refused. Every Blood call is followed by
a read of `blood_last_trap_code()`.

The 50,000 changed cases, by the Rust's answer: `verify` accepted 4,863,
`Malformed` 3,576, `HandshakeFailed` 41,561; `verify_in` accepted 1,988,
`Malformed` 3,576, `BadRetirement` 44,436; no other error from either. The
30 kinds of change (1,722 to 1,949 uses each; one case in ten gets two):
none; a bit anywhere in the signature / in c̃ / in z / in the hint; a bit of
the message, a shorter, a longer message; a bit of rho, of t1, another key;
the other of the two contexts, a random context, one over 255 bytes, a bit
of the context, a shorter context; a shorter, a longer, an empty signature;
a shorter, a longer key; a z coefficient at ±(γ1−β), one inside, and at γ1,
−γ1+1, 0; a repeated hint index, a count over ω, counts that go down,
non-zero padding, an empty hint; a random signature.

The harness can fail. Five deliberately broken copies (scratch folder only),
run at a tenth of the counts, each caught:

| Broken copy | Caught by |
|---|---|
| A: identity context `vulti/id/v2` | sign 8,000/22,000 comparisons; changed 547/10,000; wrong lengths 3; known answers |
| B: `verify_in` gives `HandshakeFailed` for a refused signature | changed 3,927/10,000; sign 2,000 + 2,000; any context 500 |
| C: a seed longer than 32 bytes is cut, not refused | wrong lengths 1,204/9,548 |
| D: the signing randomness is not wiped | sign 1,750 + 1,750 (every case whose randomness was not already zero); any context 450 |
| E: `verify_in` checks under the identity context whatever is named | sign 2,000 + 2,000; changed 553; any context 400; wrong lengths 2; known answers |

## Constant time and wipes (the wrapper only)

For the primitive this relies on `reports/crypto/mldsa.md`; the copy is the
same source, and the functions it lists are present under their names in
this library.

What the wrapper does with secrets (seed, expanded signing key, signing
randomness): copies them, hands them to `pqid.mldsa`, wipes them. In the
source no branch, index or length depends on their value. Checked in the
release arm64 static library (`objdump -d -r`):

- `PqIdentity.sign_in` (2,720 instructions: `mldsa.sign` and its signing
  loop are inlined into it). The wrapper's own first branch is
  `cmp ctx_len, #255`. Both ways out (signature made; refused) store 32
  zero bytes through the caller's `rnd` pointer and call `bzero` on the
  4032-byte signing key before returning. No division. The remaining
  branches are the signing loop's, as mldsa's report lists them.
- `pair` (key generation inlined, 496 instructions, 8 conditional branches):
  stack probe, seed length, SHAKE state flags, a loop counter, runtime frame
  flags. No division.
- The seed's holder: `bzero(ptr, 32)` then `buf_free_sized` in every
  function that releases a key (`sign_with`, `vq_public`, `vq_copy`). The
  `buf_cow` call beside it is taken only for a static buffer (capacity 0),
  which a key never is.
- `PqPublic.verify_in`, `show`, `==`: public data, variable time, marked.
- The library has `udiv`/`sdiv` only in the runtime's allocator and unwinder
  (16 functions, none of pqid or mldsa).

A finding worth keeping: **the seed is on the heap on purpose.** A variant
with the seed inline (`linear struct PqIdentity { seed: [u8; 32] }`) passes
every test and is 119 KB smaller, but its machine code moves the 32 bytes
between stack slots when the key is moved, and `release` zeroes only the
last slot: in `vq_copy` two copies (at `sp+0x00` and `sp+0x20`) are left
unwiped at return. With `Vec<u8>` there is one copy and it is the one wiped.
The Rust has the same weakness in principle (`from_seed` takes the array by
value; only its last home is zeroized).

What could not be verified:

- No constant-time checker exists for Blood; this is one compiler's output
  for one target, read by its author. No timing measurement.
- A trap skips `defer`: the only trap reachable in the wrapper is the
  impossible key-generation branch, and bounds traps inside mldsa.
- Registers and spill slots are not wiped. The 64-byte message
  representative and the rest of the signing state are mldsa's to wipe
  (its report).
- The seam's own copy of the randomness (`r` in `sign_with`) is wiped by
  `sign_in`; the harness reads it back as zero in every signing case.
- The caller's copy of a seed handed to `from_seed`/`from_slice` is the
  caller's to wipe, as in the Rust.

## Speed and size on the Mac, before the resync

Apple M5 Max, release, Blood 0.0.22 against the Rust module (libcrux-ml-dsa
0.0.12 portable underneath), `lto = true`. Median of 15 runs, each the mean
of 200 calls. Other agents were building on the machine: three measurements
gave absolute times 20% apart, the ratios held (1.52–1.54, 1.27–1.31,
1.39–1.43). The quietest run, microseconds per call:

| Operation | Blood | Rust | Blood/Rust |
|---|---|---|---|
| `public()` | 71.3 | 46.6 | 1.53 |
| `sign`, 64-byte message | 273.0 | 215.6 | 1.27 |
| `verify` | 54.5 | 38.1 | 1.43 |

The cost of making the key pair again on every call: `public()` is that
cost alone, so it is 24–26% of a Blood signature and 20–22% of a Rust one.
A pairing handshake signs once per side, so nobody notices; a caller that
signed in a loop would want the expanded key kept, which neither side
offers. Kept as the Rust has it.

Size of a small program that makes a public key, signs and verifies, over
one that does nothing (375,728 B): Blood +200,096 B, Rust +399,168 B. Of
Blood's, about 119 KB is the heap runtime that the one `Vec<u8>` brings in
(the inline-seed variant: +81,424 B; mldsa alone was +82,000 B). The Blood
cdylib is 184,893 B.

## Compiler and std notes

No compiler bug was hit; the port compiled on the second try.

- `linear` did real work: it is the Rust `Drop` made mandatory, and it
  caught missing releases on `?` paths at compile time.
- A linear struct with an inline secret array is a trap (above): moves copy
  it and nothing wipes the old slots. A "wipe on move" for secret-marked
  values, or a lint, would help.
- `@derive(Clone)` on a plain struct is refused (it is automatic).
- There is no `panic`; an impossible branch is `assert false`.
- Array lengths in types are literals: `[u8; 3309]`, `[u8; 1952]`,
  `[u8; 4032]` are written out and tied to the constants by a test.
- The first function of an object has no symbol in `objdump` output
  (`ltmp0`): `PqIdentity.sign_in` had to be found by its position.
- One heap value costs 119 KB of runtime in a static link.

## Not done

- No second independent ML-DSA (RustCrypto) in the comparison.
- The callers (`pairing.rs`, `vault.rs`, `vault3.rs`, `sync.rs`) were read
  for shapes, not ported.
- No timing measurements for constant time.

## Reproduce

```
blood/pqid/sync-mldsa.sh --check
harness-pqid/build-blood.sh
cd blood/pqid && blood test
cd harness-pqid && CARGO_TARGET_DIR=../target/m-pqid cargo test --offline -- --nocapture
CARGO_TARGET_DIR=../target/m-pqid cargo build --offline --release && ../target/m-pqid/release/bench
```

`VQ_SCALE=10` runs a tenth of the counts; `VQ_BLOOD_LIB_DIR` points the
harness at another build of the Blood library; `VQ_SEED` gives other cases.
`harness-pqid/broken.sh <folder>`; `secrets residue`; `harness-ct/tools/taint.py
<secrets> blood`.
