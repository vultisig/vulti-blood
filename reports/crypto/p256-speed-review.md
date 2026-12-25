# Review of blood/p256's speed work, by a session that did not write it

EXPERIMENT, 2026-12-25. Reviewed: blood/p256 as on main at 309fbf7 (its
last change 205e282), Linux x86-64, Blood 0.0.22 `--release`, four builds:
the default processor and plain x86-64 (`BLOOD_CPU=-march=x86-64`), each with
Blood's own LLVM and with clang (`BLOOD_RELEASE_CC=clang`). The reviewer
wrote blood/p384's speed work, which has the same shape; nothing in blood/p256
was changed. One reader, who is not a cryptographer: this is no audit.

## Verdict

**No finding against it.** In none of the four builds does a branch or an
address depend on a secret, except where accepting or refusing an input or a
nonce candidate does, as before. The inversion's step count is enough for
both moduli. Both tables are read whole, at public rows. Verification is
constant time though its inputs are public. The owner read the machine code
of its own LLVM only; the clang builds were read here and add only tests of
public things (below).

| Function | Arithmetic read | Conditional branches: default, x86-64, clang, clang x86-64 | On a secret | Verdict |
|---|---|---|---|---|
| `fp_mul`, `fp_sqr`, `fq_mul`, `mmul` (`wide_mul`, `wide_sqr`, `fp_reduce`, `fold`, `mont_mul` inlined) | yes | 0 each | none | good |
| `lt`, `point_eq`, `add`, `double`, `add_affine`, `curve_rhs`, `fsqrt`, `sswu` | yes | 0 each | none | good |
| `Scalar.add`, `.sub`, `.mul`, `.invert` | yes | 0 each | none | good |
| `divsteps` | yes | 1 each: the 60 steps | none | good |
| `minv` (`update_fg`, `update_de`, `to_62` inlined) | yes | 2 each: the 10 rounds, the limbs of the last pass | none | good |
| `fp_pow_sqrt`, `fp_pow_c1` | yes | 2, 1 each: runs of squarings | none | good |
| `times_16` | yes | 1 each: the 4 doublings | none | good |
| `mul` | yes | 4, 5, 5, 6 | none: the 65 windows, the 8 entries, and the limb edges of a digit's place (`at & 63`, limb index), all public | good |
| `mul_base` | yes | 4, 6, 5, 7 | none: the same kinds, 33 rows | good |
| `scalar_into` | yes | 1 each: the length | none | good |
| `sign_prehash` | the branches | 11, 10, 21, 20 | 2 (accepted): is the nonce candidate usable, is r or s zero | accepted |
| `encode`, `decode`, `verify_prehash`, `sig_scalars`, DER | the branches | the same kinds in all | `encode`: the identity refused; the rest public inputs | accepted |
| `reduce_wide`, `scalar_of_digest`, `expand_xmd` | the branches | 7, 7, 8, 8; 5, 5, 6, 6; 20, 20, 25, 24 | none: lengths (the byte copy, inlined) and the runtime's flag word | good |

No division in any function of the port, in any build. The differential,
rerun by the reviewer: 3,978,311 comparisons (default seed) and 3,978,106
(seed 2), 0 mismatches, 10 of 10 tests, the vectors 7 of 7.
`harness-ct/check.sh p256`, rerun by the reviewer: "7 functions, 72 places in
four builds, all accepted" (`harness-ct/accepted/p256.txt`: 18 places a
build, all accept-or-refuse). `harness-ct/tools/branch_budget.py p256` on the
four libraries: passes.

**The extra branches of clang**, read one by one: in `sign_prehash` nine
tests of the runtime's flag word after a wipe (`test [rcx], rdx`), which the
built-in back end has twice and clang unrolls, and one more test of a call's
error answer; in `mul` and `mul_base` the place of a digit computed with
branches (`cmp ecx, 0x3f`, `cmp r12, 0x10`) where the built-in back end
uses a mask; in the hashing functions, the length of a copy. None reads a
secret value. The two secret-derived branches of `sign_prehash` (`and rdx,
rax; cmp rdx, 1; jne`: the candidate nonce in range and not zero; `sete; or;
jne`: r or s zero) are at the same places in both back ends.

## The inversion (mont.blood, `minv`)

Read against libsecp256k1's `modinv64` (divsteps_62 without the variable-time
parts, update_de_62, update_fg_62, normalize_62):

- `divsteps`: the same masks (`neg`, `odd`, `swap`), the matrix started at 4
  for 60 steps (scaled by 2^62), g updated before f takes it. The masks are
  `black_box`ed; the optimiser turned two of them into branches before
  (7f6c246), and harness-ct's leaky copy keeps that form.
- The low 64 bits of f and g it looks at (`f[0] | f[1] << 62`) are enough
  for 60 steps.
- `update_de`: the multiple of m that clears the low 62 bits taken from
  `inv62`, the sign corrections `sd`, `se` by masks; d and e stay in (-2m,
  m).
- The bound: 10 rounds of 60 = 600 steps; for numbers below 2^256 the
  bound of this variant is (45907 · 256 + 30179) / 19929 = 591, the
  crate's own count. Enough for p and for n, and for 0 (f stays m, d stays
  0, the result 0).
- The end: add m if d < 0, negate if f = -1, add m if still below zero,
  each by a mask from a `black_box`ed sign, the carries arithmetic.

## The tables

- **k G** (`mul_base`, `add_base_digit`): 33 rows of 8 affine points, (j + 1)
  256^i G. The row is the digit's place, public; all 8 entries are read and
  each limb kept under a mask that is all ones for one entry; a zero digit
  adds the point and keeps `acc` by a mask; the sign by a mask. Digits are
  signed, -8 to 8 (Booth), computed without a branch on the value.
- **k P** (`mul`): 8 multiples of P, read the same way, wiped at the end.
- `times_16` uses Jacobian doublings, which are not complete: right here,
  because the identity is kept by a mask (Z stays 0 and Y is made 1, then
  never 0) and no point of the curve has order 2 (the order is odd).

## Verification's multiplication

`verify_prehash` computes u1 G with the table and u2 Q with `mul`, both
constant time, and adds them. Nothing in it is variable time, so the
question whether it is variable time only on public inputs does not arise;
its inputs (key, digest, signature) are public anyway.

## The key's residue after k G and k P

Asked of both reviewers: after the speed work the key's residue after k G
and k P went up (P-256 24 to 32 of 32 bytes, P-384 24 to 32 of 48, in runs
of 8). Measured here with `harness-ct/run.sh` (default build, built-in back
end), as whole copies / longest run / bytes in runs of 8 or more:

| After | P-256 at 205e282, key as limbs | P-384 at 06de23b, key as limbs | Rust, P-256 / P-384 |
|---|---|---|---|
| k G (`mul_base`) | 0 / 0 / 0 | 0 / 8 / 32 of 48 | limbs 1 / 32 / 32; Montgomery 1 / 48 / 48 |
| k P (`mul_point`) | 0 / 0 / 0 | 0 / 8 / 32 | the same |
| ECDH | 0 / 0 / 0 | 0 / 32 / 32 | the same |
| signing | 0 / 0 / 0 | 0 / 24 / 32 | 0 / 8 / 16; 2 whole as bytes |

**Where it comes from.** The scalar is read by `scalar_of` / `secret_of`,
which give it back by value; the caller wipes its own variable, and the
slot the value was returned in keeps it. In P-256 that is gone since
205e282, which writes the scalar into a variable the caller owns and wipes
(`scalar_into`, `secret_into`): nothing of the key is left after k G, k P,
ECDH or signing, in this run as in its owner's. In P-384 the same cure is
offered (`p384-offers/key-not-returned.patch`), measured by the ACVP
session at 0 / 0 / 0 in four builds at the same speed, and **not applied**:
it reshapes code for the sake of a wipe, which decision 11 leaves to the
owner. 06de23b (`limbs_of` inlined) does not reach it; it cleared another
copy, in blood/shares' build. So the rise is not in the arithmetic: the
speed work turned some of these helpers out of line, and a value returned
by an out-of-line function stays in its slot. Until the owner answers, this
is one more case for `scrub`.

**Not cleared by either curve:** signing leaves r d and z + r d whole (in
Montgomery form; 1 / 32 / 32 in P-256 here, 1 / 48 / 48 for r d in P-384);
with the public signature each gives the key. Found by the passkey and ACVP
sessions (66d23ad); the cure (`sign-frame.patch`) is offered and not
applied, under the same question.

## Not checked

arm64; the cases a differential cannot reach (the carry chains that a random
input meets once in 2^64); `std.crypto`; timing itself.
