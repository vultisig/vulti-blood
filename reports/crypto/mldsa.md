# ML-DSA-65 (FIPS 204) in Blood, against libcrux-ml-dsa

EXPERIMENT, 2026-12-25. Nothing here ships; no existing code, format or
parameter was changed.

## Result

The whole scope was built and it agrees with libcrux-ml-dsa 0.0.12 (the
version and features Vulti's core uses) on every case tried:

| What | Cases | Mismatches |
|---|---|---|
| Field and rounding functions against plain `%` arithmetic | 150,000 cases, 1,914,494 comparisons | 0 |
| NTT against evaluation at the roots of unity, inverse against forward | 2,000 polynomials, 8,000 comparisons | 0 |
| Key generation from random seeds: pk and sk byte-identical | 50,000 | 0 |
| Signing, random key/message (0..2000 B)/context (0..255 B)/rnd: signature byte-identical, then each side verifies the other's | 50,000 (6,250 with all-zero rnd; 5,000 also through `sign_internal`/`verify_internal`), 290,000 comparisons | 0 |
| Verification of changed signatures, messages, keys and contexts: same answer and same reason for refusal | 100,000 | 0 |
| Context longer than 255 bytes: refused by sign and verify on both sides | 500 cases, 4,500 comparisons | 0 |
| The IETF LAMPS example key (seed 00..1f): public key equals the published file | 1 | 0 |

Speed is 1.2x to 1.5x libcrux's portable code; it adds 82 KB to a binary
where libcrux adds 382 KB. In the optimized arm64 code the secret-handling
functions have no division and no conditional branch on secret data except
the two places the standard itself makes public or unavoidable (below).

Fitness: good enough to stand in for libcrux-ml-dsa **inside the
experiment**. Not production: nobody but its author has read it, constant
time is shown by reading machine code, not by a tool, and the wipes are
best-effort.

## Speed against Rust (2026-12-25, Linux x86-64, BLOOD-SPEED.md)

**Libraries.** Everything in this section and the checks that go with it link
the static archive (`--emit staticlib`), never a cdylib, so the two back ends
are two. SHA-256 of `blood/mldsa` as it is now, x86-64-v3, first 16 digits:
Blood's own LLVM `20a51920282e234e`, clang 18 `da4b3ea05756d2b2`.

**State: done,** nothing over 1.00, but signing is only just under it.

**Correction.** This report gave key generation as 0.68 of libcrux and signing
as 0.80 to 0.94. Those figures repeated one seed, key and message. With inputs
that change every call, that code was at **0.95 to 0.96 for key generation and 0.92 to
1.01 for signing** (medians 0.95 and 0.97 to 0.99). A real key is made from a
seed seen once, so these are the figures that count. (The quick/pqid session
found it, and measured 1.03 with `harness/mldsa`'s own benchmark.) In key
generation the processor had learned the branches the seed decides; they have
since been removed (next section). Now:

| Operation | Rust | Blood | Blood / Rust (range) | with one input repeated |
|---|---|---|---|---|
| keygen | 68.5 µs | 46.9 µs | **0.69** (0.68–0.73) | 0.75 |
| sign a | 189.9 µs | 192.3 µs | **0.99** (0.97–1.00) | 0.81 |
| sign b | 162.3 µs | 158.2 µs | **0.95** (0.93–0.99) | 0.90 |
| sign c | 177.3 µs | 176.3 µs | **0.97** (0.94–0.98) | 0.95 |
| sign d | 184.2 µs | 184.9 µs | **0.98** (0.95–0.99) | 0.85 |
| verify | 77.2 µs | 51.5 µs | **0.67** (0.67–0.76) | 0.66 |
| verify refused | 76.5 µs | 51.0 µs | **0.68** (0.67–0.77) | 0.66 |

64 sets of seeds, keys, messages and random bytes in turn, the same on both
sides (`harness/ct`: `vct speed`; the last column is `vct speed-one-input`);
median of 5 passes of 101 runs, nothing else of this session running, Blood's
built-in LLVM. Signing moved mostly for another reason than key generation: each
row now averages 64 signatures of different numbers of attempts, and the more
attempts, the nearer to 1.00. The four old rows added up give 0.93, against
about 0.97 now; what is left, about 0.04, was not traced.

### The half-bytes of the secret vectors: what shows, in each implementation

s1 and s2 are made by refusal: a half-byte of a stream made from the secret
seed is kept if it is below 9 (for eta = 4), else thrown away. A real key is
made from a seed seen once, so the branch this file had for each half-byte was
often guessed wrong: about a quarter of the time of a key generation. A
benchmark that repeats one seed hides that.

`eta_block` now writes every half-byte and counts only the kept ones, then
copies the kept ones out. (From the quick/pqid session's
`mldsa-eta-block.patch`, taken with one change: the patch was for eta = 4
only, and this file also serves eta = 2.) What an observer of every branch and
every address would learn:

| | A branch on | An address made from | So what shows |
|---|---|---|---|
| Blood before | each half-byte: kept or not | how many were kept so far (the place written) | which positions were refused, and so how many |
| Blood now | how many were kept in the block, and whether the polynomial is full | how many were kept so far | the same |
| libcrux 0.0.12, AVX2 | whether the polynomial is full | the refusal pattern of 4 half-bytes, as an index into its shuffle table; how many were kept so far | the same |
| libcrux 0.0.12, portable | each half-byte: kept or not | how many were kept so far | the same |

**No new leak.** The old code already wrote to an address made from the
count; valgrind did not report it because the count came about through a
branch, which it does not follow. In none of the four does a *kept* value, a
coefficient of the key, decide a branch or an address. The refused positions
do not tell the kept values if the stream is as good as random, which the
standard assumes. libcrux marks the refusals as declassified and says why in
`src/simd/avx2/rejection_sample/less_than_eta.rs`: it cites the Dilithium
round 3 specification, section 5.5, and the reference implementation, and adds
that **the text may be meant for signing only**. The reference's own code was
not at hand to read; that it does the same is libcrux's statement.

**For the owner and a cryptographer:** whether showing the refused positions
in key generation is acceptable. It is a question for libcrux as much as for
Blood, and this change does not alter it.

Checks of the change: Blood's tests 18 of 18, debug and release (one compares
with `sample_eta`, which is as it was); 2,466,994 comparisons with libcrux, 0
mismatches, NIST's ACVP vectors among the tests; ML-DSA-44 and -87 (eta = 2) in
scratch copies, a tenth of the counts, 0 mismatches; five of five broken copies
caught. Constant time in four builds: no branch follows a half-byte in any of
them; `eta_block` has 19 to 21 addresses and 6 to 10 branches, `expand_s` 14 to
20 branches, each read, each made from a count. No division. Both functions are
kept out of line so that the accepted list names them and not all of key
generation. Residue: none of the secrets looked for, in four builds. With
clang: 2,466,994 comparisons, 0 mismatches.

**A hole in the check, closed.** `check.sh` failed only on *more* places than
accepted. A copy in which a kept half-byte decides a branch had fewer, and
passed. The numbers must now be the same; that copy is in
`harness/ct/tools/leaky.py` and is caught, and the recorded runs of all six
ports still pass.

### What was done, measured with one input repeated

Machine: this session's Linux x86-64 container (4 vCPU, Intel Xeon), Blood
0.0.22 `--release` for its default processor (x86-64-v3) with **Blood's
built-in LLVM** (`BLOOD_RELEASE_CC` not set), Rust `--release` with `lto =
true`, both called through the same byte-level wrappers, back to back. "Before"
is commit 64c2b4f. Eight passes with every other job of this session stopped,
before and after in turn, each timing both sides 101 times. The container's
processor changed speed at times: used are the passes in which Rust's own time
was within 8% of its median (four or more of each eight), and the table gives
the median of their medians. libcrux runs its AVX2 code here. The four
signatures are four messages; they differ in how many attempts the standard's
loop needs.

| Operation | Rust | Blood before | Blood after | before / Rust | after / Rust (range) |
|---|---|---|---|---|---|
| keygen | 76.8 µs | 88.8 µs | 52.0 µs | 1.16 | **0.68** (0.67–0.68) |
| sign a | 87.4 µs | 130.2 µs | 73.8 µs | 1.50 | **0.80** (0.79–0.81) |
| sign b | 156.9 µs | 287.8 µs | 145.1 µs | 1.87 | **0.89** (0.88–0.91) |
| sign c | 267.5 µs | 549.5 µs | 265.2 µs | 2.07 | **0.94** (0.93–0.95) |
| sign d | 110.1 µs | 183.1 µs | 97.1 µs | 1.68 | **0.85** (0.84–0.86) |
| verify | 75.5 µs | 81.4 µs | 50.4 µs | 1.08 | **0.66** (0.65–0.67) |
| verify refused | 75.6 µs | 81.8 µs | 50.4 µs | 1.09 | **0.66** (0.66–0.67) |

Stack used, KiB, before, after and Rust: key generation 84.3, 34.8, 77.6;
signature 134.5, 132.9, 125.0; verification 91.7, 42.1, 68.2 (`harness/ct`'s
new `stack` command; the 208 and 117 named in the brief are another session's
measurement and are not what this one gives). The signature's 8 KiB over Rust
are the matrix, sized for ML-DSA-87 because a Blood array length must be a
literal.

What was done, a commit each:

1. **Both transforms layer by layer**, each layer with a constant length, so
   that the compiler makes vector code of it; the inverse transform's scaling
   is part of its last layer.
2. **A loop for each packing width**; the bit-by-bit code stays for the test
   that compares the two.
3. **Keccak on four states at once** for the matrix, the secret vectors and
   the masks (as in ML-KEM; no intrinsics).
4. **The matrix made as it is used** in key generation and verification; only
   signing, which needs it again for each attempt, keeps it.
5. **One reduction for a whole row** of matrix times vector.
6. **The hint takes the place of w1**, 8 KiB less stack.

**A finding on the way.** With the hashing inlined into its loop the compiler
kept the words of the secret seeds on the stack: 27 words of rho' after key
generation and 31 of rho'' after a signature, where the old code left none. No
test saw it, the residue run did. The absorption is out of line now, and
`clear4` writes over the lanes the permutation itself keeps on the stack.

**Keccak in std.** What still goes through `std.crypto` one state at a time
(mu, the challenge, the fifth mask of each attempt) costs no more than
libcrux's one-state code (callgrind, one signature of several attempts: 0.53
million instructions against about 0.65). A four-state function in std would
save the copies of `keccak4` in this package and in mlkem; it is not needed for
speed.

**Reruns after the last change:** Blood tests 18 of 18, dev and release;
differential 2,466,994 comparisons, 0 mismatches, 11 of 11 harness tests with
NIST's ACVP vectors among them (the harness has no second seed); five broken
copies, all caught. Built with clang: 2,466,994 comparisons, 0 mismatches, 9 of
9 tests.

**Constant time**, both x86-64 builds: valgrind reports the places accepted
before under new names: `eta_block`, which shows which secret half-bytes were
refused (at that time by a branch, `sample_eta` had it), the sampling of
the matrix from the public rho (`next_entries`), the challenge
(`sample_in_ball`) and the decisions and the released hint of `sign_mu`, 26
places as before. In `next_entries` a coefficient is written to a place that
depends on the earlier ones: public data. No division. The four-state Keccak,
the masks, both transforms, `row_times` and the packing have only loops with
fixed counts; the packing widths of the other parameter sets do not run and
were read. With clang, both processors: the same functions
(`harness/ct/accepted/mldsa.txt`); its code was not read.

**Residue:** none of the secrets looked for is found after any operation
(before, 8 bytes of s1 after a signature; Rust leaves 20 to 32 bytes of it, and
whole copies of the seeds).

`Matrix` changed shape (row i, column j at `L i + j`). No file was added and no
exported name changed.

## How the core uses ML-DSA (read, not changed)

`crates/vulti-core/src/pq_identity.rs` is the only caller of
`libcrux_ml_dsa` (`ml_dsa_65`, features `std`, `mldsa65`):

- `ml_dsa_65::generate_key_pair(seed: [u8; 32])`: the key pair is
  regenerated from the stored 32-byte seed for every `public()` and every
  signature. Seeds come from the RNG (device identity, `pairing.rs`) or from
  HKDF (`vault3.rs`, `hkdf32(&m, b"vulti/retire-pq/v3")`).
- `ml_dsa_65::sign(&signing_key, message, context, r)` with `r` = 32 fresh
  random bytes (hedged), context `b"vulti/id/v3"` (`pairing.rs` handshakes)
  or `b"vulti/retire/v3"` (`vault.rs` retirement, verified in `sync.rs`).
- `ml_dsa_65::verify(&MLDSA65VerificationKey::new(pk), message, context,
  &MLDSA65Signature::new(sig))`; every failure becomes one error.

So: KeyGen_internal(ξ), external pure ML-DSA.Sign / Verify with a context
string, randomness as an input. No pre-hash variant, no `sign_internal`.
The Blood functions have these shapes; `rnd` is always an input.

## What was written

`blood/mldsa/` (1,117 lines of code, 528 of tests):

| File | Lines | Contents |
|---|---|---|
| `params.blood` | 78 | The eight constants of the parameter set; every length and bound derived from them |
| `field.blood` | 266 | Montgomery reduction, `reduce32`, `caddq`, NTT and inverse with the 256 zetas, pointwise products, Power2Round, Decompose, MakeHint, UseHint, branch-free norm check |
| `poly.blood` | 264 | RejNTTPoly/ExpandA, RejBoundedPoly, ExpandMask's polynomial, SampleInBall, generic bit pack/unpack (t1, t0, s1, s2, z, w1), HintBitPack/Unpack with the malformed-hint checks |
| `mldsa.blood` | 407 | KeyGen_internal, Sign_internal with the rejection loop, Verify_internal, Sign/Verify with the `0 ‖ len(ctx) ‖ ctx` prefix |
| `seam.blood` | 85 | C exports for the harness |
| `mldsa_tests.blood` | 528 | 16 tests |

`harness/mldsa/` (standalone crate, own `[workspace]`, `cargo --offline`,
lock file cut from align-core's `Cargo.lock`: every crate at Vulti's
version): `src/lib.rs` 466, `tests/differential.rs` 614, `tests/vectors.rs`
140, `src/bin/bench.rs` 88, three size programs, `build-blood.sh`,
`vectors/` (the LAMPS example files).

Parameter sets: ML-DSA-44 and -87 are a change of the eight constants in
`params.blood` and nothing else. This was checked, not only claimed: two
scratch copies with only those constants changed pass the whole
differential suite against libcrux's `ml_dsa_44` and `ml_dsa_87` at a tenth
of the counts (each: 5,000 key generations, 5,000 signings, 10,000 changed
verifications, 191,000 field comparisons; 0 mismatches). They are not in the
repository.

## Tests

Blood package, `blood test`: 16 of 16 pass (also with `--release`, `--asan`
and `--guard`). They cover: reductions against `%` (4 million values);
Power2Round and Decompose against the written-out definition for **every**
residue 0..q-1; MakeHint/UseHint against the definition on 10,000+ pairs
with the edges; norm check exact at the bound at several positions; NTT
round trip and NTT multiplication against schoolbook; every packing width
round trip; sampler ranges; hint round trip and five kinds of non-canonical
hint refused; sizes; sign/verify round trip hedged and deterministic, the
internal form equal to the external one over the prefixed message; ten ways
a signature must be refused with the right reason; context 255 taken and 256
refused; wrong lengths refused; and four known answers (below).

Known answers. No ACVP or NIST KAT file for ML-DSA is on this machine:
libcrux-ml-dsa's `tests/kats` are excluded from the published crate and its
`tests/acvp.rs` needs a `libcrux-kats` crate that is not cached. The one
published vector found is the IETF LAMPS example key in the cached
`ml-dsa-0.1.2` sources (seed 00..1f and its public key); it is copied to
`harness/mldsa/vectors/` and both Blood and libcrux reproduce the public key
byte for byte. Beyond that, four fixed inputs in the core's shapes (contexts
`vulti/id/v3`, `vulti/retire/v3`, empty; rnd zero and non-zero; messages of
0, 64, 97 and 2000 bytes) are pinned by SHA3-256 digests of pk, sk and
signature: the harness asserts the digests against libcrux, the Blood
package asserts the same digests on its own.

Differential harness, `cargo test --offline` in `harness/mldsa` (9 tests,
all pass, 32 s): the table at the top. Seeds are fixed and every case has
its own generator, so a failing case replays alone. Every Blood call is
followed by a read of `blood_last_trap_code()`; no call trapped.

The 100,000 changed verifications, by libcrux's answer: accepted 3,504,
malformed hint 35,069, z out of range 2,835, commitment hash mismatch
54,339, context too long 4,253. The 26 kinds of change: none; one bit
anywhere / in c̃ / in z / in the hint / in the message / in rho / in t1 / in
the context; one z coefficient set to exactly ±(γ1−β), one inside it, γ1,
−γ1+1; a random z polynomial; hint indices swapped; a repeated index; a
count above ω; counts that decrease; non-zero padding; an index left in the
padding; another well-formed hint; an empty hint; a random hint; shorter and
longer message; another key; context of another length; context over 255; a
random signature; and in 10% of cases two changes at once.

The harness can fail. Six deliberately broken copies (scratch folder only),
each caught:

| Broken copy | Caught by |
|---|---|
| A: one zeta off by one | transform 80/160, keygen 2000/3000, sign 4600/5800 mismatches; both vector tests |
| B: Decompose multiplier 1025 → 1024 | field 2,771 mismatches; sign 22,978/29,000; vectors |
| C: hint check accepts a repeated index | verify 374/10,000 |
| D: verifier's z bound off by one | verify 94/10,000 |
| E: signer's low-bits bound off by one (changes about 1 signature in 150) | sign 36/29,000 |
| F: signer does not refuse a long context | long context 100/450 |

## Constant time

What is secret: ξ, ρ′, K, s1, s2, t0 (treated as secret), ρ″, the mask y,
w, w0 and the candidate z before acceptance.

How it is written: all arithmetic on those values is in functions marked
`@overflow(wrap)` (so no trap branch follows an addition), with masks and
shifts instead of comparisons; Decompose divides by 2γ2 with the
multiply-and-shift of the Dilithium reference code, checked against real
division for every residue; the `mod 5` of η = 2 is a multiply-and-shift;
the norm check ORs a sign bit over all 256 coefficients and has no early
exit. In the signing loop both norms (z and r0) are computed in full before
the first accept-or-retry branch, and the c·t0 norm and the hint count
before the second: the loop branches on two bits per attempt and on nothing
else.

What was checked, by disassembling the release arm64 static library
(`objdump -d -r`) and reading every conditional branch:

| Function (secret input) | Instr. | Cond. branches | Division | What the branches are |
|---|---|---|---|---|
| `add_to`, `sub_from` | 176 each | 0 | 0 | straight-line NEON |
| `mul_acc`, `mul_to`, `mul_by`, `reduce`, `caddq_all`, `split_t` (Power2Round), `split_w` (Decompose), `hint_poly` (MakeHint + count), `norm_exceeds`, `vec_exceeds` | 32–80 | 1 each | 0 | the loop counter |
| `ntt` | 528 | 12 | 0 | loop counters (zetas folded in as constants) |
| `inv_ntt` | 2,368 | 7 | 0 | loop counters |
| `pack` | 48 | 4 | 0 | bit count, output position and length |
| `unpack` | 80 | 9 | 0 | bit count, input position and length |
| `sign_mu` (the signing loop; `sample_mask` inlined) | 2,177 | 72 | 0 | 36 public lengths/bounds/counters; 10 SHAKE state flags; 18 runtime frame flags around wipes; 6 hint bits while packing the accepted signature; **2 accept-or-retry decisions** |
| `vd_keygen` (KeyGen_internal inlined) | 491 | 10 | 0 | lengths, counters, SHAKE state and frame flags |
| `sample_eta` (RejBoundedPoly) | 144 | 9 | 0 | counters, SHAKE flags, and **2 on the secret-derived half-byte** (keep or reject low, high) |

Loads indexed by a register: only by loop counters and public positions in
these functions. The whole library has no `udiv`/`sdiv` outside the
runtime's allocator. `norm_exceeds`, `hint_poly` and `split_w` compile to
NEON compare-and-mask code (`cmlt`, `cmge`, `bic`, `orr`), no select on
flags. A first build did have six overflow-trap branches (`b.vs`) on the sum
of the hint counts in `sign_mu`; they were found in the disassembly and
removed with `@overflow(wrap)`.

The exceptions, stated plainly:

1. **The rejection loop** branches twice per attempt on whether the attempt
   is accepted. Public by FIPS 204 and the Dilithium specification (5.5).
   The number of attempts, hence signing time, depends on the secret key and
   message, as in every implementation.
2. **`sample_eta`** (now `eta_block`, without that branch, and the same shown:
   "The half-bytes of the secret vectors" above) branches on each half-byte of SHAKE256(ρ′ ‖ nonce) to
   keep or reject it. This is the standard's rejection sampler and libcrux
   and the reference code do the same; it shows which stream positions were
   rejected, not the values kept. Key generation only.
3. **`sample_in_ball`** is variable time on c̃. For an accepted signature c̃
   is public; for a rejected attempt it is not published, and libcrux
   declassifies it at the same point with the same argument (random-oracle
   model). Marked in the source.
4. Verification is variable time throughout (public data); marked.

What could not be verified:

- Blood has no constant-time checker (`blood test` offers `--guard`,
  `--asan`, `--tsan`, `--ubsan`; nothing ctgrind-like), so the claim rests
  on reading one compiler's output for one target (arm64, release). Another
  target or compiler version needs the reading redone. No timing measurement
  was made.
- std's SHAKE absorbs secrets (ξ, ρ′, K, ρ″). Its permutation
  `keccak_f1600` has one conditional branch (the round counter) and no
  division; the absorb and squeeze code (28 and 117 conditional branches)
  was not read branch by branch.
- Wipes: every secret buffer and polynomial is cleared with
  `std.mem.volatile_zero*` (the `bzero` calls are present in the machine
  code), but a trap skips `defer`, the compiler may keep secrets in
  registers or spill slots that are not cleared, and the caller's copy of
  the expanded signing key is the caller's to wipe (libcrux does not wipe it
  either, as `pq_identity.rs` notes).
- Whether the multiplier on the target CPU is constant time is assumed
  (it is on Apple arm64).

## Speed and size on the Mac, before the speed work

Apple M5 Max, release, Blood 0.0.22 against libcrux-ml-dsa 0.0.12 portable
(what Vulti's features select on arm64), rustc 1.100.0, `lto = true`. Median
of 15 runs, each the mean of 200 calls; three such measurements agreed
within 10% (ratios seen across all runs: 1.40–1.47, 1.22–1.30, 1.39–1.55). Microseconds per call:

| Operation | Blood | libcrux | Blood/libcrux |
|---|---|---|---|
| Key generation | 60.7 | 41.8 | 1.45 |
| Sign, 64-byte message, context `vulti/id/v3` | 179.4 | 145.1 | 1.24 |
| Verify | 50.5 | 34.2 | 1.48 |

Blood signing pays for computing both norms before the first decision
(libcrux stops at the first failing check).

Size of a small program that generates a key, signs and verifies, over one
that does nothing (375,728 B): with Blood +82,000 B, with libcrux
+382,480 B. The Blood cdylib alone is 151,566 B.

## Compiler and std notes

No compiler bug was hit. Things worth knowing:

- Array lengths must be literals, so storage is sized for the largest
  parameter set (8 polynomials a vector, an 8×8 matrix written out as 64
  `Poly.zero()`); non-`Copy` structs have no `[x; N]` initializer.
- `f(mut a, b, a)` is refused (`aliased_call_arguments`), which is right;
  an in-place `mul_by` was added.
- `std.bytes.Bytes` cannot be indexed with `[]`; tests use fixed arrays.
- `buf[0..64]` as input and `mut buf` as output of the same call is refused
  (`live_view`).
- The default checked arithmetic puts a trap branch after every `+`: any
  function that touches secret integers needs `@overflow(wrap)`, and
  forgetting it is silent. That is how the six `b.vs` got in. A lint for
  "checked arithmetic on a value marked secret" would have caught it.
- std has no incremental-squeeze gap: `Shake128/256.update`, `squeeze`,
  `finish_into_wipe` were enough. Nothing was missing from std for this.
- The static library's `bl` targets are unresolved under `otool -tv`;
  `objdump -d -r` shows the relocations.

## Not done

- No ACVP sigGen/sigVer/keyGen vectors (not on disk; no network).
- HashML-DSA (pre-hash) is not written; the core does not use it.
- Signing with a malformed private key (out-of-range s1/s2 nibbles) was not
  compared; both sides decode without a range check, the core never passes
  one.
- No second independent reference (RustCrypto `ml-dsa` is in the cache but
  was not linked).

## Reproduce

```
harness/mldsa/build-blood.sh
cd blood/mldsa && blood test
cd harness/mldsa && CARGO_TARGET_DIR=../target/m-mldsa cargo test --offline -- --nocapture
CARGO_TARGET_DIR=../target/m-mldsa cargo build --offline --release && ../target/m-mldsa/release/bench
```

`VD_SCALE=10` runs a tenth of the counts; `VD_BLOOD_LIB_DIR` points the
harness at another build of the Blood library.
