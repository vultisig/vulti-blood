# The Ed25519 group and FROST(Ed25519, SHA-512) in Blood, against curve25519-dalek and frost-ed25519

EXPERIMENT. Nothing here ships. Written 2026-12-25 with Blood 0.0.22 on macOS arm64.

## Result

All six parts of the task were written and tested: the field, the scalars, the
curve, Ed25519 verification, FROST with the core's key tweak, and nonces that
cannot be used twice.

- **Every differential test passes with 0 mismatches**, at or above every
  count asked for (table below). Given the same nonce randomness, the Blood
  code and frost-ed25519 3.0.0 produce the same nonces, commitments, binding
  factors, signature shares and signature, byte for byte, in 50,000 two-signer
  signings; the signatures verify under ed25519-dalek 3.0.0; signings where
  one signer is Blood and the other Rust (both ways round) verify too.
- **The RFC 9591 Ed25519 vector passes** value by value (nonces, commitments,
  binding factors, both shares, the signature), in Blood's own tests and
  through the harness on both sides.
- **Nonce reuse does not compile.** Three ways of misusing nonces were tried
  and the compiler refused each (quoted below).
- **Constant time:** the optimized arm64 code of every function that handles
  a secret has no branch on secret data, no division and no secret-indexed
  load, with one branch I chose to keep and describe below. This was read
  from the disassembly and probed with a timing test; it is not proven by a
  tool, because Blood has none.
- **Speed:** 1.2 to 3 times slower than the Rust crates on most operations,
  5 to 7 times on base-point multiplication (no precomputed table). A whole
  two-signer signature takes 1.2 to 1.3 times as long.
- **Not done / not verifiable:** secrets in registers and in most
  intermediate values are not wiped; the field has no direct comparison with
  dalek (dalek keeps its field private); nothing was reviewed by a
  cryptographer.

## Signing: a frame of its own, the stack below written over (decision 14)

**rho e, lambda s and lambda c s were left whole on the stack by every `sign`.**
lambda and c are public, so each of the last two gives the key share. Earlier
searches here did not look for products; the sshroot session found them.

`sign` now runs in `sign_frame` and then writes over the 10 KiB of stack below it.
At the return of `frost.sign`, in four builds with six sets of inputs, nothing of the
nonces, the share, rho e, d + rho e, lambda s or lambda c s is on the stack, in any
of the four forms looked for. **Still there:** 8 bytes of lambda c s in a register,
in two of the four builds, which waits for the compiler's `@scrub`. Rust's side leaves the share,
the nonces, d + rho e, lambda s and lambda c s whole (`sign-patch-or-scrub.md`).

Not covered: `commit`, and the frames of a package that calls `sign`.
`harness/ct/residue.sh frost <check.sh's work dir>` fails if any of it comes back; it
failed in all 24 runs on a copy where the writing over is lost.

Gate, on 6648ead: Blood's tests 17 of 17, debug and release; 2,580,000
comparisons, 0 mismatches, with each back end (this harness has no second
seed), the RFC 9591 vector among the tests; 9 of 9 broken copies caught, 8 by the
differential, one of them of the new frame, and 1 by Blood's tests alone, as
before; `check.sh` 8 places in four builds, the one of `sign` now in `sign_frame`.
There is no branch budget for this port. Speed, before and after in turn, 64 sets
of inputs, 5 passes: `sign` 0.47 and 0.46 of Rust, no other row moves beyond its
spread. Stack 12.2 KiB for 10.0 (Rust 12.7).

## Speed against Rust (2026-12-25, Linux x86-64, BLOOD-SPEED.md)

**Libraries.** Everything in this section and the checks that go with it link
the static archive (`--emit staticlib`), never a cdylib, so the two back ends
are two. SHA-256 of `blood/frost` as it is now, x86-64-v3, first 16 digits:
Blood's own LLVM `10a4214277efc522`, clang 18 `1e8e2503044b9fa3`.

**State: done,** nothing over 1.00.

Machine: this session's Linux x86-64 container (4 vCPU, Intel Xeon), Blood
0.0.22 `--release` for its default processor (x86-64-v3) with **Blood's
built-in LLVM** (`BLOOD_RELEASE_CC` not set), Rust `--release` with `lto =
true`, both called through the same byte-level wrappers, back to back. "Before"
is commit 64c2b4f. Eight passes with every other job of this session stopped,
before and after in turn, each timing both sides 101 times. The container's
processor changed speed at times: used are the passes in which Rust's own time
was within 8% of its median (five or more of each eight), and the table gives
the median of their medians. curve25519-dalek runs its AVX2 code for the
variable-base multiplications here.

| Operation | Rust | Blood before | Blood after | before / Rust | after / Rust (range) |
|---|---|---|---|---|---|
| scalar mul | 178 ns | 208 ns | 112 ns | 1.16 | **0.63** (0.63–0.63) |
| scalar invert | 12.2 µs | 16.9 µs | 6.55 µs | 1.38 | **0.54** (0.54–0.54) |
| scalar add | 110 ns | 118 ns | 64 ns | 1.06 | **0.59** (0.58–0.60) |
| scalar sub | 109 ns | 118 ns | 65 ns | 1.08 | **0.60** (0.59–0.60) |
| scalar neg | 137 ns | 116 ns | 64 ns | 0.85 | **0.47** (0.47–0.47) |
| scalar wide | 98 ns | 110 ns | 62 ns | 1.15 | **0.63** (0.63–0.64) |
| mul point | 40.5 µs | 87.2 µs | 35.6 µs | 2.10 | **0.87** (0.84–0.88) |
| mul base | 13.9 µs | 78.2 µs | 11.1 µs | 5.61 | **0.80** (0.79–0.80) |
| commit | 72.8 µs | 157.1 µs | 22.8 µs | 2.15 | **0.32** (0.31–0.32) |
| sign | 464.1 µs | 559.6 µs | 212.4 µs | 1.19 | **0.46** (0.45–0.46) |
| key package | 180.0 µs | 328.0 µs | 80.6 µs | 1.78 | **0.45** (0.44–0.46) |
| check point | 78.4 µs | 158.5 µs | 60.8 µs | 2.00 | **0.78** (0.76–0.78) |
| point add | 12.1 µs | 26.1 µs | 10.0 µs | 2.17 | **0.83** (0.83–0.83) |
| a P plus b B | 39.3 µs | 110.5 µs | 36.4 µs | 2.76 | **0.92** (0.83–0.94) |
| ed25519 verify | 40.6 µs | 114.5 µs | 37.1 µs | 2.75 | **0.91** (0.87–0.92) |
| frost verify | 217.7 µs | 247.1 µs | 87.8 µs | 1.14 | **0.40** (0.38–0.41) |
| verify share | 457.6 µs | 1024.8 µs | 361.5 µs | 2.21 | **0.79** (0.78–0.80) |
| aggregate | 455.3 µs | 715.6 µs | 264.5 µs | 1.56 | **0.58** (0.58–0.59) |

### The same with inputs that change every call

The table above repeats one key, seed and nonce, which the processor can learn
if code branches on them (it did so for ML-DSA, `mldsa.md`). Measured again
with 64 sets of keys, seeds and nonces used in turn, the same on both sides
(`harness/ct`: `vct speed`; the last column is `vct speed-one-input`). Median
of 10 passes of 101 runs, with nothing else of this session running, Blood's
built-in LLVM; the machine changes speed, so the ranges are wide. No ratio of
an operation of the protocol moves by more than 0.02. The scalar operations of
about 0.1 µs move with the processor's speed, in both ways of measuring:
nothing to correct.

| Operation | Rust | Blood | Blood / Rust (range) | with one input repeated |
|---|---|---|---|---|
| scalar mul | 195 ns | 134 ns | **0.68** (0.61–0.73) | 0.62 |
| scalar invert | 12.7 µs | 7.0 µs | **0.56** (0.54–0.58) | 0.54 |
| scalar add | 136 ns | 92 ns | **0.66** (0.58–0.81) | 0.59 |
| scalar sub | 122 ns | 70 ns | **0.59** (0.58–0.82) | 0.59 |
| scalar neg | 146 ns | 70 ns | **0.48** (0.47–0.65) | 0.48 |
| scalar wide | 103 ns | 66 ns | **0.65** (0.64–0.84) | 0.65 |
| mul point | 40.4 µs | 35.6 µs | **0.90** (0.88–0.99) | 0.88 |
| mul base | 14.1 µs | 11.2 µs | **0.79** (0.69–0.80) | 0.80 |
| commit | 75.6 µs | 25.1 µs | **0.33** (0.30–0.35) | 0.32 |
| sign | 466.8 µs | 212.8 µs | **0.46** (0.45–0.48) | 0.46 |
| key package | 177.6 µs | 79.3 µs | **0.45** (0.44–0.47) | 0.45 |
| check point | 76.4 µs | 57.8 µs | **0.80** (0.76–0.91) | 0.78 |
| point add | 11.6 µs | 9.6 µs | **0.83** (0.82–0.83) | 0.83 |
| a P plus b B | 40.9 µs | 36.7 µs | **0.91** (0.88–1.05) | 0.93 |
| ed25519 verify | 41.3 µs | 37.6 µs | **0.92** (0.89–1.05) | 0.92 |
| frost verify | 214.9 µs | 86.7 µs | **0.41** (0.40–0.50) | 0.41 |
| verify share | 451.8 µs | 358.4 µs | **0.80** (0.78–0.88) | 0.80 |
| aggregate | 451.0 µs | 265.8 µs | **0.59** (0.58–0.61) | 0.59 |

What was done, a commit each:

1. **Carries from the processor** (`std.u64.carrying_add`, `mul_wide`) in
   place of carries worked out with logic operations. That alone halved most
   times: any other port with a `cy`, `bw` or `mac` written in logic
   operations has the same to gain.
2. **Scalars**: products unrolled, using that two words of l are 0 and 2^60;
   a square of its own; four exponent bits at a time for the inverse.
3. **Points**: s P with 64 digits from -8 to 8 and a table of eight, read in
   full; **s B from a fixed table** (256 multiples of B, 24 KiB of public
   data, written by `harness/frost/gen-base.py` and worked out again by a
   Blood test), the digit's row read in full; doublings without the
   coordinate they do not need.
4. **Public scalars** (verification, the order check): signed digits that are
   mostly zero, with 64 odd multiples of B (6 KiB). Variable time, as dalek's
   `vartime_double_scalar_mul_basepoint` is: every input is a public key, a
   signature or a commitment.
5. **The field in four words of 64 bits** instead of five of 51, and cheaper
   sums for numbers known to be below 2^255 + 2^12.

Nothing is over 1.00.

**A finding on the way.** The optimiser made branches of ten carries in the
doublings of a secret multiple, in the default x86-64 build, not in the plain
one (clang does the same). Every test passed; the taint run of `harness/ct`
reported it. The carry is now hidden from the optimiser (`back` in
field.blood), and `harness/ct/tools/leaky.py` keeps the leaking form as a copy
the check must report.

**Reruns after the last change:** Blood tests 17 of 17, dev and release, among
them new fixed vectors for the order check: points of small order in every
encoding, of mixed order, and of order l. Differential 2,580,000 comparisons, 0
mismatches, 11 of 11 harness tests (the harness has no second seed). Eight
broken copies: seven caught by the differential; the eighth, a second carry
forgotten, needs a sum within 38 of 2^256 and is caught by the Blood tests
alone. Built with clang: 2,580,000 comparisons, 0 mismatches, 11 of 11 tests.

**Constant time**, both x86-64 builds: valgrind reports two branches, both
accepted before: whether a share is a number below l, in `sign` and
`key_package`; no address. `field.mul`, `square`, `add_pick`, `add_base_digit`,
`times_16`, `mul`, `mul_base` and the scalar functions have only loops with
fixed counts. The two tables are read in full for a secret digit; `ODD` and the
table of `sum_vartime` are read by index, for public scalars only. No division
outside the runtime's allocator. With clang, both processors: the same two
places (`harness/ct/accepted/frost.txt`); its code was not read.

**Residue:** the same whole copies as before after every operation. Rust leaves
as many or more, but for the 64 random bytes of `commit`: one copy in Blood,
none in Rust. The nonces on the stack after `commit` and `sign` are still
there, on both sides.

Copies of this folder: `Fe` is four words now (`w0` to `w3`), `reduce` is gone
from field.blood, and a `Point`'s coordinates must come from `mul`, `square`,
`neg`, `of_words` or `decode` (they are "tight"). No file was added.

## What was written

| File | Lines | What |
|---|---|---|
| `blood/frost/field.blood` | 276 | integers mod 2^255 - 19, five 51-bit limbs: add, sub, mul, square, invert, sqrt_ratio_i, encode, decode, constant-time equal / select |
| `blood/frost/scalar.blood` | 212 | integers mod l, four 64-bit words, Montgomery reduction: add, sub, mul, reduce from 32 and 64 bytes, canonical check, invert, wipe |
| `blood/frost/edwards.blood` | 179 | extended coordinates: decompress, compress, add, double, negate, constant-time `mul` / `mul_base`, variable-time `double_mul_base_vartime` / `mul_vartime`, torsion and small-order checks |
| `blood/frost/ed25519.blood` | 27 | Ed25519 verify |
| `blood/frost/frost.blood` | 489 | FROST: H1 to H5, commit, binding factors, group commitment, Lagrange coefficients, challenge, sign, share verification, aggregation with the cheater named, verification, the core's tweak and moved keys, the linear `Nonces` |
| `blood/frost/seam.blood` | 312 | C exports for the harness only |
| `blood/frost/frost_tests.blood` | 440 | 14 tests |
| `harness/frost/src/lib.rs` | 730 | both sides behind the same function shapes |
| `harness/frost/tests/differential.rs` | 785 | the differential tests |
| `harness/frost/tests/vectors.rs` | 152 | known answers on both sides |
| `harness/frost/src/bin/bench.rs` | 166 | speed, and the timing probe |

Design choices worth knowing:

- Field limbs follow dalek's bounds (results below 2^52, inputs to a
  multiplication below 2^54). Blood has no 128-bit integer, so products are
  `mul_hi` plus a wrapping multiply with hand-written carries.
- Scalars use Montgomery reduction over four 64-bit words rather than
  dalek's 52-bit limbs. Outputs are identical; the method differs.
- `mul` is a fixed 4-bit window: 64 rounds of four doublings and one
  addition, the table entry picked by reading all sixteen under masks.
  `mul_base` is the same function on B: there is no precomputed table.
- Point addition is the unified formula, which is complete on this curve, so
  it has no special cases.
- Accept / reject follows the Rust crates exactly: `decompress` takes what
  dalek's `CompressedEdwardsY::decompress` takes (a y of p or more is read
  mod p; x = 0 with the sign bit set is read as x = 0); a FROST group element
  must also be non-identity and torsion-free, as frost-ed25519 requires;
  Ed25519 verify needs s below l and compares the 32 bytes of R, as
  ed25519-dalek's default `verify` does (so it accepts a small-order key with
  s = 0 where dalek does).
- FROST checks happen in frost-ed25519's order, and a wrong share names the
  first cheater in identifier order, as its `aggregate` does.
- Randomness is an input: `commit(secret, random: [u8; 64], ...)`. Nothing
  in the package draws random bytes.

## Tests in Blood

`blood test` in `blood/frost`: **14 passed, 0 failed**. The same 14 pass with
`--release`, `--release --asan`, `--release --ubsan` and `--guard`.

They cover: RFC 8032 tests 1 to 3 (key and signature also checked against
Blood's own `std.crypto` Ed25519 from the seed) with single-bit changes
refused; s + l refused; the RFC 9591 vector, every value; what `decompress`
and FROST's `element` refuse (identity, order 2, order 8, y = p + 1, x = 0
with the sign bit, a mixed-order point); what `sign` refuses (too few
commitments, missing or incorrect own commitment, duplicate, zero identifier,
bad points); wrong shares naming their signer; the core's moved key signing
as a plain Ed25519 key that `std.crypto.ed25519_verify_bytes` accepts; edges
of the field and of l; constant-time and variable-time multiplications
agreeing.

The RFC 8032 vectors were typed from memory. They are cross-checked in
`harness/frost/tests/vectors.rs` against ed25519-dalek signing from the seed.
The RFC 9591 vector is read from frost-ed25519 3.0.0's own
`tests/helpers/vectors.json` in the local cargo registry.

## Differential results

`cargo test --offline` in `harness/frost`, seeded (seed `0x5eedf05720261225`,
eight threads, each case replayable from seed, thread and number). Final run,
against the library as it now stands:

| Test | Cases | Asked | Mismatches |
|---|---|---|---|
| Field operations (add, sub, mul, square, invert, neg, re-encode, sqrt_ratio_i, equal, sign, repeated squaring, unreduced sums into mul) | 1,000,000 | 1,000,000 | 0 |
| Scalar operations (add, sub, mul, invert, neg, reduce from 32 and 64 bytes, canonical check) | 1,000,000 | 1,000,000 | 0 |
| Point decompress / compress, with identity, small-order, torsion-free and FROST-element flags | 200,000 (+ 54 fixed) | 200,000 | 0 |
| Scalar multiplications (constant-time s*P and s*B, variable-time s*P and a*P + b*B) | 100,000 | 100,000 | 0 |
| Point add, double, negate, subtract, equal | 100,000 | — | 0 |
| Ed25519 verify, 12 of 16 kinds mutated | 100,000 | 100,000 | 0 |
| FROST whole two-signer signings (each also run mixed, both orders) | 50,000 | 50,000 | 0 |
| FROST under the core's moved keys (tweak, key package, whole signing) | 10,000 | — | 0 |
| FROST with one thing wrong, 11 kinds | 20,000 | 20,000 | 0 |

Detail:

- **Inputs** are random or at an edge: around 0, p, l, 2p, 2l and 2^256;
  single bits; limbs or words of all ones; p or l with top bits set
  (non-canonical encodings).
- **Decompress:** of the 200,000 encodings, 147,708 decompressed (48,878 of
  them group elements for FROST) and 52,292 did not, the same on both sides.
  The fixed 54 are every small-order encoding with either sign bit and every
  y from p to p + 18 with either sign bit.
- **Ed25519 verify:** 27,050 accepted by both, 72,950 refused by both.
  Mutations: one bit of signature, key or message; s + l; s at an edge;
  small-order key with s = 0 and small-order R; key plus a small-order
  point; R or key replaced by any encoding; wrong lengths.
- **FROST signings:** keys dealt by frost-ed25519 (`generate_with_dealer`,
  threshold 2, 2 to 5 members, identifiers 1..n or random 16-bit numbers in a
  quarter of cases), a random pair of signers in random order, messages of 0
  to 199 bytes. Each case compares nonces, commitments, the identifier's
  bytes, both binding factors, both shares, share verification (right and
  wrong), the signature, then checks it under ed25519-dalek and under both
  sides' FROST verify. Then, with fresh randomness: Blood signer + Rust
  signer + Rust aggregator, and Rust signer + Blood signer + Blood
  aggregator, each verified by ed25519-dalek.
- **One thing wrong:** a bit flipped in a share; another scalar as a share; a
  signer using a wrong secret; another commitment at the aggregator; a bit
  flipped in a commitment; a small- or mixed-order commitment; a wrong
  verifying share; a list whose commitment for the signer is not its own;
  the signer missing from the list; too few signers; another message. In
  every case both sides refuse at the same step with the same code, naming
  the same signer where one is to blame. About 1,800 cases per kind.

One failure occurred on the way and was mine, not the code's: the first full
run failed `frost_corrupted` because my expectation for "a flipped bit that
still gives a valid commitment" named the wrong signer. Both sides had agreed
with each other. I corrected the expectation and reran everything.

### The field has no direct dalek comparison

curve25519-dalek 5.1.0 keeps its field private (`pub(crate) mod field`). The
1,000,000 field cases are therefore compared with big-integer arithmetic mod
p (`num-bigint` 0.4.8, already in Vulti's lock file), including a
re-implementation of what dalek documents for `sqrt_ratio_i`. dalek itself is
the reference from points up: the 200,000 decompressions run its
`sqrt_ratio_i`, and every point operation runs its field.

### The harness can fail

Six deliberately broken copies were built in the scratch folder and run at a
tenth of the counts. Each was caught:

| Broken copy | Caught by |
|---|---|
| Field: a carry dropped in `mul` | field, points, Ed25519, all FROST tests |
| Scalars: canonical check accepts l itself | scalars (`op 7 a edd3f5…10: 1 vs 2`) |
| Decompress refuses x = 0 with the sign bit (RFC 8032 strictness, unlike dalek) | points_decompress, points_arithmetic, ed25519_verify |
| `sign` skips the check of its own commitment | frost_corrupted (`blood answers, rust refuses with -206`) |
| Ed25519 verify accepts s of l or more | ed25519_verify (kind 8) |
| `aggregate` names the last cheater, not the first | frost_corrupted (`blood refuses with -100002, rust with -100001`) |

## Nonce safety

`Nonces` is a `linear struct` with private fields. `sign` takes it by `move`,
copies the two nonces to locals, wipes the original in place, and wipes the
locals on every returning path. `Nonces.discard` wipes nonces that will sign
nothing. From a scratch copy of the package with misuse added, the compiler
said:

```
[access] rejected use_after_move: use of moved value `n` (moved at expr 25)
14 |     let z2 = frost.sign(move n, k, signers, [2u8])?
13 |     let z1 = frost.sign(move n, k, signers, [1u8])?     `n` moved here

[access] rejected linear_not_consumed: linear value `n` must be consumed before scope exit
22 |     let n = frost.commit(k.secret, r, mut c)

[access] rejected not_copyable: `.clone()` on a type parameter needs `std.Clone` in its bounds
31 |     let m = n.clone()
```

The same rule bit my own test: committing for the second signer before the
first had signed was refused, because the second nonces would have been left
unconsumed if the first signing failed.

Two limits:

- **`priv` fields are readable anywhere in the same package.** A fourth
  misuse test, reading `n.hiding` from another namespace of the package,
  compiled and ran. The protection holds against other packages, not against
  code added to this one.
- **The harness needs nonces as bytes.** Round one and round two are separate
  calls from Rust, so `Nonces.export_for_harness` and
  `Nonces.restore_for_harness` exist and are named for what they are. A real
  port would delete them and the single-use guarantee would then be complete
  within the package's API.

## Constant time

What I did: disassembled the release static library
(`objdump -d -r target/m-frost/blood/libvf_frost.a`) and, for every function
that touches a secret, counted conditional branches, `udiv`/`sdiv`, and
register-indexed loads, then read each one.

| Function | Instructions | Conditional branches | Divisions | Indexed loads |
|---|---|---|---|---|
| `field.mul` | 276 | 0 | 0 | 0 |
| `field.square` | 164 | 0 | 0 | 0 |
| `field.pow22501` (inversion, square root) | 395 | 3: the loop counters of the repeated squarings | 0 | 0 |
| `field.eq_mask` | 76 | 0 | 0 | 0 |
| `field.sqrt_ratio_i` | 208 | 0 | 0 | 0 |
| `scalar.mont` | 170 | 1: the loop over four words | 0 | 1: `b[i]`, i the loop counter |
| `scalar.add` / `sub` / `mul` / `from_wide` / `from_bytes_mod_order` | 65 / 64 / 20 / 111 / 16 | 0 | 0 | 0 |
| `edwards.add` / `double` / `compress` | 248 / 193 / 131 | 0 | 0 | 0 |
| `edwards.mul` (secret scalar) | 592 | 2: the 64-window loop and the 16-entry scan | 0 | 1: the scalar's byte `e[i >> 1]`, i the loop counter |
| `frost.h3` (nonce derivation) | 88 | 1: the hash object's "wiped" flag | 0 | 0 |
| `frost.commit` | 133 | 0 | 0 | 0 |
| `frost.sign` | 542 | 15, listed below | 0 | 0 |

No `udiv` or `sdiv` appears in any function of the package.

The 15 branches in `frost.sign`:

- 13 are on public data or runtime state: the count of signers against the
  threshold, whether the public session computation failed, the search for
  the signer's identifier in the list (three), two bounds checks on public
  indexes, and six tests of a runtime flag read from thread-local storage
  on exit paths (not data of the function).
- **1 is on whether the signing share is below l**
  (`tbnz x12, #0x3f` after the borrow chain). I kept it on purpose: a share
  of l or more is malformed input, and frost-ed25519 branches at the same
  point when it deserializes a `SigningShare`. It reveals only that the share
  is valid.
- 1 is the result of `std.crypto.ct_eq` on the two public commitments.

Observations:

- The compiler turned some of my mask selections into `csel` / `cset`
  (`scalar.add`, `scalar.mont`, `from_wide`, `sign`: 4 to 15 each). These are
  conditional selects, not branches; no mask was turned into a branch.
- `frost.key_package` (adding the public tweak to the secret share) was
  inlined into the seam's export and was not isolated as its own symbol. It
  uses the same `scalar.add` and has the same "is the share below l" branch.
- `std.crypto.Sha512`, `volatile_zero` and `memcpy` are called with secrets
  and were not read.

**Timing probe.** `bench timing` runs a fixed secret against random secrets,
interleaved at random with all inputs generated beforehand, drops the slowest
tenth, and reports Welch's t. Three runs:

| Call | Samples kept | t, run 1 | t, run 2 | t, run 3 (final library) |
|---|---|---|---|---|
| s*B, s = 0 / 1 / 16 / l - 1 against random | ~18,000 + 18,000 each | -1.24 / +1.80 / +2.18 / +0.01 | -2.25 / +0.32 / +0.85 / +0.21 | -1.71 / +1.04 / -1.18 / +0.16 |
| s*P, s = 0 / l - 1 against random | ~18,000 + 18,000 | -1.33 / -0.05 | +2.67 / -1.30 | +1.57 / -0.98 |
| scalar multiply, one factor 0 / l - 1 | ~180,000 + 180,000 | +1.22 / -0.25 | +0.14 / +1.18 | +1.88 / -1.79 |
| commit, signing share 0 / l - 1 | ~9,000 + 9,000 | -0.99 / +0.01 | +1.04 / +2.53 | +1.19 / -1.07 |
| CONTROL: variable-time s*P, s = 1 against random | ~4,500 + 4,500 | -108 | -723 | -505 |

Every |t| is under 4.5; the control is far over it. A first version of the
probe showed t of about -22 for scalar multiplication: that was the probe
(the random class called dalek just before the timed call), and it went away
when inputs were generated beforehand. The machine was shared with other
agents' builds during these runs, so the probe is weak evidence, not proof.

**What I could not check:**

- Blood has no constant-time checker. `blood test` offers `--guard`,
  `--asan`, `--tsan`, `--ubsan` only. Nothing like ctgrind was run.
- Only arm64 macOS code was read. Another target or compiler version could
  compile the same source differently.
- Whether `umulh` / `mul` are data-independent in time on a given CPU is a
  property of the CPU, not checked here.

## Wiping

Wiped with `volatile_zero`: the two nonces inside `Nonces` (in place, in
`sign` and in `discard`), their copies in `sign` on every returning path, the
three secret scalars in `sign` and the two in `commit`, H3's digest and hash
state, and the scalar's bytes in `edwards.mul`. The zeroing stores are
present in the disassembly of `sign` (which has one return, reached by every
path) and of `commit`. `KeyPackage.wipe` is for the holder to call.

Not wiped, and not reachable from Blood:

- **Moving a linear value leaves its bytes behind.** `commit` builds the
  `Nonces` in a local and returns it; the compiled code copies the 128 bytes
  to the caller's slot and returns without zeroing the local, so the two
  nonces stay on `commit`'s dead stack frame until something overwrites
  them. Seen in the disassembly (`ldp q0, q1, [sp, #0x260]` /
  `stp q0, q1, [x19, #0x40]`, then the epilogue). The language gives no way
  to build the value in the caller's slot or to wipe the source of a move.

- Copies the compiler keeps in registers and spill slots. In `sign` the
  nonces are visibly loaded into callee-saved registers.
- Field elements and points derived from a secret (the accumulator and the
  window value in `edwards.mul`), and Montgomery temporaries in
  `scalar.mont`. They are `Copy` structs of named fields, which
  `volatile_zero` cannot take.
- A trap skips `defer`, so a trap in `sign` after the scalars exist would
  skip their wipes. No test trapped.

## Speed on the Mac, before the speed work

Release, median of 9 runs, same machine, same call shape on both sides
(bytes in, bytes out, so each includes decoding and encoding). The machine
was busy with other agents' work, so read the ratios, not the absolute
numbers.

| Operation | Blood ns | Rust ns | Blood / Rust |
|---|---|---|---|
| scalar multiply mod l | 152 | 123 | 1.2x |
| scalar from 64 bytes | 88 | 67 | 1.3x |
| scalar invert | 12,318 | 9,366 | 1.3x |
| point decompress + compress + order checks | 152,527 | 78,264 | 1.9x |
| point add (decompress 2, add, compress) | 19,322 | 8,728 | 2.2x |
| s*P, constant time | 79,242 | 35,046 | 2.3x |
| s*B, constant time | 77,946 | 11,186 | 7.0x |
| a*P + b*B, variable time | 99,987 | 38,039 | 2.6x |
| Ed25519 verify, 100-byte message | 113,675 | 37,356 | 3.0x |
| FROST round one (commit) | 137,557 | 77,473 | 1.8x |
| FROST round two (one signature share) | 561,049 | 453,782 | 1.2x |
| FROST aggregate (and verify) | 619,331 | 447,580 | 1.4x |
| FROST whole two-signer signature | 2,300,539 | 1,830,821 | 1.3x |

This is the run against the library as it now stands. An earlier run on a
quieter machine, before the last small change (wiping five scalars), was
about 1.5 to 2 times faster on both sides with ratios of 1.1x to 3.0x, and
5.4x for s*B (44,498 ns against 8,239 ns); a whole signature then took
1,196,380 ns against 968,892 ns.

Where the gap comes from: dalek uses a precomputed table for B and windowed
non-adjacent forms for variable-time work; the Blood code uses a plain 4-bit
window and bit-by-bit double-and-add. FROST rounds are close because most of
their time is the torsion check on each incoming point, which is a full
multiplication by l on both sides.

**Size:** the release cdylib is 201,646 bytes (`__TEXT` 163,840), runtime
included; the static library is 684,440 bytes. For scale, the xchacha
experiment's cdylib is 151,344 bytes, so the group and FROST add roughly
50 KB over a Blood library that already carries the runtime. This is not a
measured delta against the same library without this code.

## Compiler bugs and std gaps

No compiler bug was hit. The code compiled and passed its first vectors on
the first or second attempt at each stage.

Gaps:

- **No 128-bit integer.** `std.u64.Wide` is a pair with no arithmetic; every
  wide accumulation is hand-written carries. This is the main cost in
  readability and probably in speed.
- **No public curve arithmetic in std.** `std.crypto` has Ed25519 keygen,
  sign and verify only.
- **No constant-time checker**, and no way to mark a value secret.
- **No way to wipe a `Copy` struct of named fields.** `volatile_zero` takes
  byte slices and `volatile_zero_slice` takes slices of zeroable items, so
  `Sc { w: [u64; 4] }` can be wiped and `Fe { a0..a4 }` cannot.
- **`priv` is package-wide for reads**, so a linear type's secret fields can
  be copied out by any code in the package.
- `Bytes.as_slice()` does not exist (`view_of()` does); the compiler's hint
  said so.
- `blood lint` gives two advices (`Point` and `Signer` are large `Copy`
  structs, which is intended) and three `silent_catch` warnings in the seam
  and tests. Nothing else.

## What I could not verify

- Constant time beyond reading arm64 disassembly and the timing probe.
- That no copy of a nonce or share survives in memory after `sign`.
- The field against dalek directly (private in dalek; see above).
- The core's `tweak` / `moved` / `key_package` against the core itself: they
  are private functions of `vulti-core`, so the harness transcribes them
  using the same crates (curve25519-dalek 5.1.0, sha2 0.11.3). The Blood code
  matches that transcription in 10,000 cases, and signatures made under the
  moved key verify under ed25519-dalek. The core's `Signable` check (what may
  be signed) is not part of this work.
- More than two signers. The code takes any number, but every differential
  signing used exactly two, as the core does.
- Identifiers other than 16-bit numbers (frost-ed25519 allows any non-zero
  scalar; the core uses device ids).
- frost-ed25519 3.0.0 itself builds on curve25519-dalek 4.1.3, while the core
  uses 5.1.0 directly. Point and scalar tests compare with 5.1.0; the
  "is a FROST element" flag and all FROST values compare with frost-ed25519,
  so with 4.1.3.
- No side of DKG, resharing, or serialization of key packages was written;
  the task did not ask for them.

## Fitness, inside the experiment only

As a stand-in for curve25519-dalek, ed25519-dalek's verify and frost-ed25519's
two-round signing inside this experiment: **fit**. It agrees byte for byte on
2.5 million cases including every malformed input I could construct, refuses
what they refuse with the same blame, and its API makes nonce reuse a compile
error, which the Rust core also achieves by moving `Nonces`.

Not for production, for reasons testing cannot remove: constant time is read
from one target's assembly rather than guaranteed by the language; secrets
linger in registers and intermediates; the arithmetic is new code no
cryptographer has reviewed; and base-point multiplication is five times
slower than it needs to be.

## How to rerun

```
harness/frost/build-blood.sh
cd blood/frost && blood test
cd harness/frost && CARGO_TARGET_DIR=../target/m-frost cargo test --offline -- --nocapture --test-threads 1
CARGO_TARGET_DIR=../target/m-frost cargo run --offline --release --bin bench            # speed
CARGO_TARGET_DIR=../target/m-frost cargo run --offline --release --bin bench timing     # timing probe
```

`VF_SCALE=0.01` runs a hundredth of every count. The full run takes about a
minute and a half on eight threads.
