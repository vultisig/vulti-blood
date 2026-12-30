# ML-KEM-768 (FIPS 203) in Blood (experiment, 2026-12-25)

**Result: it works and it agrees with libcrux. A from-scratch ML-KEM-768 in
Blood gave the same bytes as `libcrux-ml-kem` 0.0.12 in every comparison:
0 mismatches in 1,856,000 comparisons at the required 100,000 iterations per
test, and 0 in 18,560,000 at 1,000,000. The independent known answers on this
disk (Go's self-test vector and Go's accumulated hashes) pass. In the arm64
release code no conditional branch, division instruction or table lookup
depends on a secret. It is 1.25 to 1.5 times slower than libcrux's NEON code
and about 1.25 times faster than libcrux's portable code.** Nothing here
ships; nothing was committed.

It is fit to stand in for libcrux inside the experiment. It is not fit for
production: libcrux is formally verified and this is neither verified nor
reviewed by anyone, and its constant-time behaviour rests on reading one
build of one target, with a pre-alpha compiler that promises nothing about it.

Note for the owner: the standing rules for this repo (RULES.md) say agents
never write a cryptographic primitive. This task asked for exactly that, as
an experiment in new folders. It stayed inside them and touches no shipped
code, wire format or stored data.

## Speed against Rust (2026-12-25, Linux x86-64, BLOOD-SPEED.md)

**Libraries.** Everything in this section and the checks that go with it link
the static archive (`--emit staticlib`), never a cdylib, so the two back ends
are two. SHA-256 of `blood/mlkem` as it is now, x86-64-v3, first 16 digits:
Blood's own LLVM `54b19d7d82d4e442`, clang 18 `cc12aab9049ba797`.

**State: done,** nothing over 1.00.

Machine: this session's Linux x86-64 container (4 vCPU, Intel Xeon), Blood
0.0.22 `--release` for its default processor (x86-64-v3) with **Blood's
built-in LLVM** (`BLOOD_RELEASE_CC` not set), Rust `--release` with `lto =
true`, both called through the same byte-level wrappers, back to back. "Before"
is commit 64c2b4f. Eight passes with every other job of this session stopped,
before and after in turn, each timing both sides 101 times. The container's
processor changed speed at times: used are the passes in which Rust's own time
was within 8% of its median (five or more of each eight), and the table gives
the median of their medians. libcrux runs its AVX2 code here.

| Operation | Rust | Blood before | Blood after | before / Rust | after / Rust (range) |
|---|---|---|---|---|---|
| keygen | 21.8 µs | 20.2 µs | 14.8 µs | 0.95 | **0.68** (0.65–0.68) |
| encaps | 22.9 µs | 28.3 µs | 16.1 µs | 1.26 | **0.70** (0.70–0.71) |
| decaps | 22.9 µs | 35.5 µs | 20.6 µs | 1.55 | **0.90** (0.89–0.91) |
| decaps rejected | 23.0 µs | 33.2 µs | 18.9 µs | 1.44 | **0.80** (0.79–0.82) |

### The same with inputs that change every call

The table above repeats one key, seed and nonce, which the processor can learn
if code branches on them (it did so for ML-DSA, `mldsa.md`). Measured again
with 64 sets of keys, seeds and nonces used in turn, the same on both sides
(`harness/ct`: `vct speed`; the last column is `vct speed-one-input`). Median
of 10 passes of 101 runs, with nothing else of this session running, Blood's
built-in LLVM; the machine changes speed, so the ranges are wide. No ratio
moves by more than 0.02, and no range leaves the other: nothing to correct.

| Operation | Rust | Blood | Blood / Rust (range) | with one input repeated |
|---|---|---|---|---|
| keygen | 23.4 µs | 17.1 µs | **0.70** (0.67–0.78) | 0.70 |
| encaps | 23.2 µs | 17.2 µs | **0.73** (0.70–0.80) | 0.71 |
| decaps | 23.4 µs | 21.3 µs | **0.91** (0.88–0.97) | 0.89 |
| decaps rejected | 23.8 µs | 19.2 µs | **0.81** (0.78–0.83) | 0.80 |

`decaps` includes the hash check of the key, which libcrux does not do.

What was done, a commit each:

1. **The transforms layer by layer**, each with a constant length, which is
   what lets the compiler make vector code of them, and Montgomery products
   from the high halves of 16-bit products.
2. **A loop for each packing width** instead of one that goes bit by bit.
3. **Keccak on four states at once** for the matrix and the noise: one round
   written for one state inside a loop over four, plain Blood, no intrinsics,
   no newer processor asked for. Same streams, same bytes.
4. **Ciphertexts compared a word at a time**, still to the end, whatever
   differs.

Nothing is over 1.00.

**Keccak.** The hashes G, H and J still go through `std.crypto` one state at a
time; `mldsa.md` has the comparison with libcrux's one-state code.

**Reruns after the last change:** Blood tests 19 of 19, dev and release;
differential 1,856,000 comparisons, 0 mismatches, 8 of 8 harness tests with
NIST's ACVP vectors among them (the harness has no second seed); both broken
copies caught. Built with clang: 1,856,000 comparisons, 0 mismatches, 7 of 7
tests.

**Constant time**, both x86-64 builds: valgrind reports branches and addresses
in `gen_matrix` and `sample_ntt` alone: the rejection sampling of the matrix,
from rho, which is half of the public key (it counts as secret in the run
because it is hashed from the seed). `gen_matrix` is new there: a coefficient
is now always written and only counted if it is below q, so the place it is
written to depends on the earlier ones. Same data, same standing. The
four-state Keccak, the noise, both transforms, the packing and the comparison
have no branch but loops with fixed counts. No division. With clang, both
processors: the same two functions (`harness/ct/accepted/mlkem.txt`); its code
was not read.

**Residue:** the same whole copies as before (z and 24 bytes of s after key
generation, the shared secret after the others; Rust leaves more). Stack used,
KiB: 28.1 for key generation, 25.0 and 26.1 for the others, where it was 21.7,
18.6 and 19.7 (Rust 32 to 33): the four Keccak states.

No file was added and no exported name changed.

## What Vulti's core uses

`seal3.rs` and `pairing.rs` (worktree `align-core`) use
`libcrux_ml_kem::mlkem768` only, four calls:

| libcrux call | What it is | Blood |
|---|---|---|
| `generate_key_pair(seed: [u8; 64])` | KeyGen_internal(d, z), seed = d ‖ z | `keygen_internal(d, z, ek, dk)` |
| `validate_public_key(&ek)` | the encapsulation key modulus check | `check_ek(ek)` |
| `encapsulate(&ek, m: [u8; 32])` | Encaps_internal(ek, m) | `encaps(ek, m, ct, ss)`, which checks the key first |
| `decapsulate(&dk, &ct)` | Decaps_internal(dk, c) | `decaps_internal` (lengths only, as libcrux) and `decaps` (also the key's hash check) |

Vulti keeps only the 64-byte seed and regenerates the key pair before each
decapsulation.

## What was written

| File | Lines | What |
|---|---|---|
| `blood/mlkem/params.blood` | 45 | the parameter set (K, ETA1, ETA2, DU, DV), the derived lengths, the error type |
| `blood/mlkem/field.blood` | 160 | Montgomery and Barrett reduction, the root table, NTT, inverse NTT, base multiplication |
| `blood/mlkem/poly.blood` | 193 | uniform rejection sampling (SHAKE128), centered binomial sampling (SHAKE256), compress, decompress, byte encode and decode |
| `blood/mlkem/kpke.blood` | 115 | K-PKE KeyGen, Encrypt, Decrypt |
| `blood/mlkem/mlkem.blood` | 118 | KeyGen_internal, Encaps_internal, Decaps_internal with implicit rejection, the input checks |
| `blood/mlkem/seam.blood` | 61 | seven C functions (`vb_mlkem_*`) |
| `blood/mlkem/mlkem_tests.blood` | 433 | 16 Blood tests |
| `blood/mlkem/package.blood`, `.gitignore` | 15, 2 | the package |
| `harness/mlkem/` (Rust, its own crate with an empty `[workspace]`) | 940 | the two implementations side by side, the differential test, the benchmark and timing test, the size programs, `build-blood.sh` |

Blood: 692 lines of implementation and seam, 433 of tests. SHA3-256,
SHA3-512, SHAKE128, SHAKE256 and `ct_copy_if`, `ct_is_zero_u64` are Blood's
`std.crypto`, called and not audited here.

**The other parameter sets are a constants change, and this was tried.** With
K, ETA1, ETA2, DU, DV set for ML-KEM-512 and then for ML-KEM-1024 and nothing
else touched, all tests passed and the accumulated hash of 100 keys equalled
the values RustCrypto's `ml-kem` 0.3.7 publishes for those sets
(`449120c6…`, `c3ffe9eb…`). The constants were then put back to 768. One
limit of the language shapes this: array lengths must be literals, so the
storage types are sized for K = 4 and the loops run to K. For 768 that wastes
a quarter of each vector's stack space.

## Tests in the package: 16, all pass

`blood test` (debug), `--release`, `--guard`, `--release --guard`, `--asan`,
`--release --asan` and `--ubsan`: 16 passed, 0 failed each time.

- Arithmetic: compression equals the rounded division for every input and
  every width (1, 4, 5, 10, 11 bits); the multiply-and-shift equals the
  division by q for every value it can meet (6,817,409 values); decompression
  likewise; Barrett over all 65,536 inputs; Montgomery over its input range;
  the inverse transform undoes the transform; the transform multiplies
  polynomials as schoolbook multiplication does; encodings round-trip at every
  width; noise stays within eta.
- Round trip (20 keys); determinism and dependence on every input.
- Implicit rejection: a ciphertext with one bit flipped (first bit, last bit
  and a spread between) gives a secret that differs from the real one, is the
  same on a second call, equals SHAKE256(z ‖ c) computed apart, and is never
  an error.
- Malformed input: an encapsulation key with a coefficient of q, q + 1 or
  4095 in the first, a middle or the last place is refused and nothing is
  written, q − 1 is accepted; a decapsulation key whose embedded key or stored
  hash was altered is refused; every wrong length is refused.
- Known answers, see below.

The tests were checked to be able to fail: with one digit of three expected
values changed, exactly those three tests failed.

### Known-answer vectors: what was on disk and what was not

There are **no FIPS 203 / ACVP / KAT files in the cached libcrux crate**: the
published crate excludes its `tests` directory. RustCrypto's `ml-kem` crates
in the cache ship without the ACVP JSON too. Nothing was downloaded. What is
on disk, and is used:

| Source | What | Independent of libcrux? | Result |
|---|---|---|---|
| Go 1.27.4, `crypto/internal/fips140/mlkem/cast.go` | fixed d, z, m: SHA-256 of dk, the shared secret, the rejection secret for the all-zero ciphertext | yes | pass |
| Go 1.27.4, `crypto/mlkem/mlkem_test.go` `TestAccumulated` | SHAKE128 over ek, ct, ss and a rejection secret for 100 and for 10,000 keys | yes | pass (`1114b1b6…`, `8a518cc6…`) |
| RustCrypto `ml-kem` 0.3.7, `tests/accumulated.rs` | the same with dk included, 100 and 10,000 keys | no: its file says the values were computed with libcrux | pass (`8d65b902…`, `f959d18d…`) |

So official NIST vectors were not run. The Go values come from an
implementation that passes them, which is the nearest thing available offline.

## Differential harness: 0 mismatches

`harness/mlkem` links the Blood static library into a Rust test binary and
calls libcrux at the pinned version through the same entry points Vulti uses.
Inputs come from a seeded generator, so any failure names an iteration that
replays; a mismatch is recorded by iteration and field, never by bytes.
libcrux here means its default on this Mac (NEON); its portable code is
compared as well where said.

| Test | Iterations | Comparisons | Mismatches |
|---|---|---|---|
| Random seeds: ek, dk, ct, ss equal; Blood decapsulates libcrux's ciphertext with libcrux's key and the reverse; portable libcrux on one iteration in eight | 100,000 | 962,500 | 0 |
| Damaged ciphertexts (20,000 each of: one bit, 2 to 16 bits, all bytes random, a random run of random bytes, one byte set to a constant): same rejection secret from both, equal to SHAKE256(z ‖ c), different from the real secret | 100,000 | 400,000 | 0 |
| Encapsulation keys: 62,500 with coefficients ≥ q (q, q + 1, 4095, random, one or many, first and last place included), 12,500 of random bytes, 25,000 valid ones (a coefficient of q − 1, or only rho changed). Same verdict from both; the malformed ones refused by both; Blood's `encaps` refuses exactly those; for accepted keys ct and ss equal | 100,000 | 437,500 | 0 |
| Decapsulation key check against libcrux's `validate_private_key`, damage in s, in the embedded key, in the hash, in z, or none | 10,000 | 36,000 | 0 |
| Outside the standard's promises: unchecked decapsulation with keys never generated (random bytes; secret coefficients up to 4095), Blood against both libcrux flavours | 10,000 | 20,000 | 0 |
| Wrong lengths refused, nothing written; built for K = 3 | 2 tests | | pass |

Total at the default count: **1,856,000 comparisons, 0 mismatches** (7 tests
pass, 10.4 s). The same with `MLKEM_N=1000000`: **18,560,000 comparisons, 0
mismatches** (108 s).

The harness was checked to be able to fail. With compression's rounding
constant changed from 1664 to 1665, three tests failed (3,527 mismatches in
4,000 seeds). With the constant-time copy shortened by one byte, three tests
failed (7,962 mismatches in 4,000 damaged ciphertexts).

## Constant time: what was checked and what was not

How the code is written:

- Arithmetic modulo q is Montgomery and Barrett reduction on 16 and 32-bit
  integers. There is no `/` and no `%` outside the tests.
- Compression divides by q with a multiplication by 2580335 = ⌈2³³/q⌉ and a
  shift, checked exhaustively against the real division. This is the place
  where KyberSlash was.
- Every arithmetic function is marked `@overflow(wrap)`. Blood's default
  arithmetic traps on overflow, which puts a branch on the result of each
  operation: a branch on secret data, even if never taken.
- The loop bounds and the root-table index are public counters. The bit
  packer's inner loop runs on the bit count.
- Decapsulation compares the ciphertexts by OR-ing the differences of all
  bytes, turns that into one bit with `std.crypto.ct_is_zero_u64`, and copies
  the rejection secret over the real one with `std.crypto.ct_copy_if`.
  `std.crypto.ct_eq` was not used because it returns a `bool`, and turning a
  `bool` into a mask would be left to the compiler.
- Rejection sampling branches on the SHAKE128 stream of rho, which is public.
  The key checks branch on public key bytes.
- Wiped before return: G's output (rho ‖ sigma, and K ‖ r), every noise
  buffer, the secret vectors s, e, y, e1, e2, the message polynomial, the
  intermediate polynomials, the decrypted message, the rejection secret, the
  re-encrypted ciphertext, and every hash state fed a secret. The
  decapsulation key is read in place and never copied.

What was inspected: the release build (`blood build --release`, the library
the harness links), disassembled for arm64. The secret-handling functions were
kept out of line (`@inline(never)`) so that each is its own symbol.

| Function | Conditional branches | Division | Register-indexed loads |
|---|---|---|---|
| `ntt`, `inv_ntt`, `basemul_acc`, `cbd` | loop counters only (3, 4, 1, 1) | none | none |
| `reduce`, `to_mont`, `add_to`, `sub_from` | none (straight-line vector code) | none | none |
| `encode_poly` (compression, message encode) | 8: the width d, the bit count, the output bound, the loop counter | none (`madd` by a constant, shift) | by the loop counter |
| `decode_poly` (decompression, message decode) | 13: d, the bit count, the input bound, the loop counter | none | by the input position |
| `differ` (the ciphertext comparison) | 3: lengths and the loop counter | none | by the loop counter |
| `std.crypto.ct_copy_if` (the select) | lengths only; the copy is and/or with the mask | none | none |
| `decaps_internal`, `kpke_encrypt`, key generation, `encaps` | lengths, hash-state flags (wiped, squeezing), the runtime's own per-thread counter | none | none on secret data |
| `std.crypto.keccak_f1600` | 1: the round counter | none | 2, by the round |

No `udiv` or `sdiv` exists anywhere in the object file. No conditional branch
found depends on a secret.

Three things the compiler did that are worth knowing:

1. It rewrote two bit-mask expressions into flag selects. `(x >> 31) & q` on
   a secret coefficient became `cmp; csel`, and `ct_is_zero_u64` became
   `cmp; cset`. These are not branches and are data-independent on arm64, so
   nothing is wrong here. But it shows the source's branch-free form is not
   what reaches the machine, and that `black_box` in `std.crypto`'s helpers
   did not stop the rewrite. On another target or version the same freedom
   could produce a branch.
2. `std.mem.volatile_zero` and `volatile_zero_slice` are emitted as calls to
   `bzero` and plain vector stores of zero. They are present in the release
   code (seen in `decaps_internal` and `kpke_encrypt`), so the wipes were not
   optimised away. They are not volatile writes in the C sense.
3. The NTT and the reductions were auto-vectorised, which is where the speed
   comes from.

Tooling: Blood 0.0.22 has **no ctgrind-style checker locally**. `blood guide
testing` and `blood test --help` offer `--guard`, `--asan`, `--tsan` and
`--ubsan`, which are memory checks; they were run and pass. libcrux's own
secret-independence check uses Valgrind, which does not exist for this Mac.
`blood build --emit ir` refused the library package ("expected exactly one
build entry"), so the machine code was read and the IR was not.

A statistical timing test was run as a weaker, independent check (`bench
timing`: 200,000 samples per test, 5 rounds, Welch's t after dropping the
slowest tenth, both classes in equal heap pools). |t| above 4.5 is the usual
sign of a difference.

| Classes | Blood, largest \|t\| of 5 | libcrux, largest \|t\| of 5 |
|---|---|---|
| decaps: valid ciphertext / one bit damaged | 3.34 | 2.24 |
| decaps: valid ciphertext / random bytes | 3.64 | 2.91 |
| decaps: one ciphertext / varying valid ones | 2.97 | 2.91 |
| encaps: m all zero / random m | 0.91 | 2.38 |
| encaps: m all zero / m all ones | 2.01 | 3.40 |
| control: two pools of the same kind | 4.50 | 2.34 |
| keygen: one seed / varying seeds | 1452 | 2111 |

Nothing detected on the secret paths, for either. The control reaching 4.50
once shows the noise floor of this machine with other work running. Key
generation differs hugely in both implementations and is expected to: the
matrix is rejection-sampled from rho, which is public. A first version of this
test showed |t| = 24 to 66 for "one ciphertext / varying"; that was the test
(a hot stack buffer against a 557 KB pool), and it went away when both classes
used equal pools.

**Not checked:**

- Any target but macOS arm64, any build but `--release`, any compiler but
  0.0.22. Nothing in Blood promises that a later build keeps these properties.
- The LLVM IR, and any tool-based proof of secret independence.
- `std.crypto`'s sponge code beyond the permutation (absorb, squeeze, padding).
- Whether multiplication is data-independent on this CPU is assumed; the DIT
  bit is not set by Blood (nor by libcrux).
- Wipes were seen in the machine code, not confirmed by scanning memory after
  a call. Copies the compiler keeps in registers, NEON registers or spill
  slots are not wiped. Blood's volatile zero has no guarantee written down.
- Power, electromagnetic and fault attacks.

## Speed on the Mac, before the speed work

Apple M5 Max, release builds, one thread. Each figure is the median of 15
runs of 2,000 calls, implementations interleaved; the table gives the median
of three such sessions. Microseconds per call.

| Operation | Blood | libcrux as Vulti calls it (NEON) | libcrux portable | Blood / NEON | Blood / portable |
|---|---|---|---|---|---|
| keygen from seed | 14.40 | 11.52 | 18.20 | 1.25 | 0.79 |
| encaps (Blood's includes the key check) | 15.89 | 11.92 | 19.60 | 1.33 | 0.81 |
| key check alone | 0.24 | 0.79 | 0.73 | 0.30 | 0.33 |
| decaps, as libcrux (no key check) | 19.12 | 12.64 | 23.86 | 1.51 | 0.80 |
| decaps with the hash check | 20.07 | | | | |
| keygen + decaps (what Vulti does to open) | 33.02 | 24.32 | 41.76 | 1.36 | 0.79 |

Other agents were building on the machine during these sessions. A quieter
run earlier gave figures about 10% lower for everything with the same ratios
(Blood 13.1 / 14.4 / 16.8, NEON 10.8 / 11.1 / 11.9, portable 16.9 / 18.3 /
21.5). libcrux lets the portable code be called directly
(`mlkem768::portable`), and `mlkem768::neon` measured the same as the default.

The gap to NEON is hand-written vector code plus, probably, the SHA-3
instructions; Blood's Keccak is scalar. No effort was spent on speed beyond
the reference algorithm, and keeping the leaf functions out of line for
inspection costs a little.

## Size

The same small program (keygen, key check, encaps, decaps), stripped, arm64:

| Program | Bytes | Over the empty program |
|---|---|---|
| without ML-KEM | 360,048 | |
| with the Blood library | 478,000 | +117,952 |
| with libcrux (default) | 691,512 | +331,464 |
| with libcrux (portable calls only) | 691,520 | +331,472 |

Sizes move in 16 KiB pages. Blood's figure includes its runtime (allocator,
trap handling), which a program already using Blood would not pay twice; the
Blood shared library alone is 151,566 bytes. libcrux's includes its SHA-3.

## Compiler bugs and gaps in std

No compiler bug was hit. The code compiled and passed its known answers on the
first complete run. Gaps and surprises:

- Array lengths must be literals: no `[T; K]` from a constant. Storage is
  sized for the largest parameter set.
- No constant-time checker, and no way to mark a value secret so the compiler
  refuses to branch on it.
- `black_box` in the `ct_*` helpers does not prevent the compiler turning a
  mask into a compare and select (harmless on arm64, see above).
- `ct_eq` and `ct_eq_fixed` return `bool`; a caller who needs a mask has to
  write the comparison again.
- `blood build --emit ir` does not work for a library package.
- A Blood export that traps returns 0, so 0 cannot be a success code. The seam
  returns 1 for success for that reason.
- Not Blood's fault: with `libvb_mlkem.a` and `libvb_mlkem.dylib` in one
  directory the linker took the dylib; the archive is built into its own
  directory.

## Could not verify

- Official NIST ACVP vectors (not on disk; nothing was downloaded).
- Constant time beyond what is listed above.
- That the two implementations agree on inputs neither the random tests nor
  the directed cases reached. Agreement on 18.5 million comparisons is
  evidence, not proof; libcrux has a proof and this has none.
- The code was written and read by one agent in one session. No second reader.

## How to run

```
cd blood/mlkem && blood test                  # 16 tests
harness/mlkem/build-blood.sh                  # the Blood libraries
cd harness/mlkem
export CARGO_TARGET_DIR=$PWD/../target/m-mlkem
cargo test --offline --release -- --nocapture # 7 tests, 100,000 iterations each
MLKEM_N=1000000 cargo test --offline --release -- --nocapture
cargo build --offline --release --bins
$CARGO_TARGET_DIR/release/bench               # speed
$CARGO_TARGET_DIR/release/bench timing        # timing test
```

The harness's `Cargo.lock` started as a copy of `align-core`'s and resolved
offline to the same versions (libcrux-ml-kem 0.0.12, libcrux-sha3 0.0.12 and
their pins). The repo's root `Cargo.toml` and `Cargo.lock` were not touched.
