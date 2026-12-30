# Review of blood/p384's speed work, by a session that did not write it

EXPERIMENT, 2026-12-25. Reviewed: blood/p384 at 030956a and its one later change,
e9f45fc (both on main), Linux x86-64, Blood 0.0.22 `--release`. The reviewer had written a version of its own of the
same functions, not used here; no code was changed. One reader, who is not a
cryptographer: this is no audit.

## Verdict

**No finding against it.** No branch and no address depends on a secret in any
of four builds (default processor and plain x86-64, each with Blood's own LLVM
and with clang) but where accepting or refusing an input or a nonce does. The
inversion's step count is right for both moduli. The table of G is read in
full for every digit. One remark on fragility and one piece offered, below.

| Function | Arithmetic read | Conditional branches, four builds | On a secret | Verdict |
|---|---|---|---|---|
| `row`, `add_row`, `wide_mul`, `wide_sqr` (inlined) | yes | none | none | good |
| `step_p`, `step_n`, `fold`, `redc_p`, `redc_n` (inlined) | yes | none | none | good |
| `fmul`, `fsqr`, `qmul`, `from_mont_p`, `from_mont_n`, `madd` | yes | 0, 0, 0, 0 each | none | good |
| `lt`, `Scalar.sub`, `times`, `times_base`, `point_eq` | yes | 0, 0, 0, 0 each | none | good |
| `divsteps` | yes | 1, 1, 1, 1: the 62 steps | none | good, see the remark |
| `combine`, `signed_row`, `blend` (inlined in the inversions) | yes | none | none | good |
| `invert_p`, `invert_n` | yes | 1, 1, 1, 1: the 15 rounds | none | good |
| `add`, `double`, `curve_rhs` | yes | 0, 0, 0, 0 each | none | good |
| `add_affine` (inlined), `add_base` | yes | 0, 1, 0, 1: the eight entries, where not unrolled | none | good |
| `mul_base` | yes | 5, 5, 5, 5: fixed loops | none | good |
| `mul` | yes | 3, 3, 3, 3: fixed loops | none | good; slower than it need be |
| `fsqrt`, `root_power` | yes | 3, 3, 3, 3: fixed loops | none | good |
| `encode` | the branches | 5 each | 1: the identity is refused | accepted |
| `sign_prehash` | the branches | 12, 12, 14, 14 | 5: is the nonce candidate usable, is r or s zero | accepted |
| `Scalar.eq`, `mneg` | yes | 0, 0, 0, 0 | not run by `harness/ct` | good by reading alone |

No division instruction in any function of the port, in any build. The
places on a secret are the same in the four builds, 19 each with those of the
seam (`harness/ct/accepted/p384.txt`).

**e9f45fc** writes `wide_mul` out as one body. Read limb by limb: the six rows
are those of `row`, each added one limb higher than the one before, every
carry into the next limb, the last of each row into the limb above it. The
taint run and `branch_budget.py` were run again on it, four builds: the same
places, every function within its budget. The counts in the table and what
stays on the stack are of 030956a.

## The inversion

- **Iterations.** 15 rounds of 62 steps, 930, always, zero included. The
  variant starts at delta = 1/2 (`zeta` = -1). crypto-bigint 0.7.12, which the
  `p384` crate uses, takes (45907 bits + 30179) / 19929 steps
  (`modular/safegcd.rs`, `iterations`): 886 for 384 bits, for any odd modulus
  and any number of that size. p and n are odd and of 384 bits and the number
  inverted is below them, so 930 is enough. This leans on the published
  bound; it was not proven here.
- **No overflow.** After 62 steps |u| + |v| and |q| + |r| are at most 2^62, so
  the factors fit 64 bits with their sign, a row u f + v g stays below 2^446
  in seven limbs, and its quotient by 2^62 is exact and no larger than f and g
  were. The decisions of the 62 steps need the lowest 62 bits of f and g; 64
  are given.
- **`blend`.** d and e are in 0 to m; m - d stands for -d (m for d = 0, which is
  allowed). The sum is at most 2^62 m, one Montgomery step makes it less than
  (2^62 m + 2^64 m) / 2^64 < 2 m, and `reduce_once` brings it below m.
- **The factor `inv`.** Each round divides d and e by 2^64 and f and g by 2^62,
  so 15 rounds leave 2^-30 too much, and e starts at R^2 2^30: right, and the
  Blood test of the constants checks it.
- **The final sign.** `csel(mask_of((f[6] >> 63).black_box()), ...)`: in all
  four builds masks and `and`/`or`, no jump.

## The table of G

25 rows of eight, row i the multiples 1 to 8 of 2^(16 i) G. The recoding
turns the scalar into 97 digits from -8 to 8 with a carry worked out by
additions and shifts (a digit of 16 becomes 0 with 1 carried: its size is 0
and the entry read is thrown away). `add_base` takes the row by the digit's
place, which is public, and reads all eight entries, each limb under a mask.
The sum for digit 0 is computed and discarded by a mask, so `add_affine`,
which is not complete for the identity, never gives a result that is used
there. valgrind finds no address made from the scalar. Digits, signs, the
entry read and its coordinates are wiped.

## With inputs that change every call

**Libraries.** Everything in this section and the checks that go with it link
the static archive (`--emit staticlib`), never a cdylib, so the two back ends
are two. SHA-256 of `blood/p384` as it is now, x86-64-v3, first 16 digits:
Blood's own LLVM `f4a48c3884f44e5b`, clang 18 `69916d605c69ae43`.

As for the other ports (`mldsa.md` says why): 64 sets of keys and nonces in
turn, the same on both sides, median of 5 passes of 101 runs, Blood's built-in
LLVM, on main's version. No operation of ECDSA, ECDH or k P is over Rust's time, and none of
their ranges leaves that of one input repeated. Over 1.00: `type neg`, about
0.1 µs, by the call through C.

| Operation | Rust | Blood | Blood / Rust (range) | with one input repeated |
|---|---|---|---|---|
| scalar mul | 229 ns | 167 ns | **0.71** (0.71–0.73) | 0.71 |
| scalar invert | 5.6 µs | 2.8 µs | **0.50** (0.40–0.51) | 0.45 |
| type add | 177 ns | 171 ns | **0.95** (0.94–0.99) | 0.86 |
| type sub | 190 ns | 177 ns | **0.94** (0.89–0.97) | 0.92 |
| type neg | 113 ns | 122 ns | **1.10** (1.08–1.15) | 1.08 |
| type mul | 251 ns | 229 ns | **0.91** (0.84–0.95) | 0.84 |
| type invert | 6.7 µs | 3.4 µs | **0.51** (0.45–0.52) | 0.51 |
| type times g | 516.9 µs | 333.0 µs | **0.64** (0.61–0.64) | 0.62 |
| mul base | 519.1 µs | 63.8 µs | **0.12** (0.12–0.12) | 0.12 |
| mul point | 518.4 µs | 272.5 µs | **0.53** (0.49–0.53) | 0.51 |
| ecdh | 521.1 µs | 274.0 µs | **0.52** (0.50–0.53) | 0.50 |
| sign | 277.2 µs | 72.7 µs | **0.26** (0.23–0.26) | 0.25 |
| sign der | 277.5 µs | 72.9 µs | **0.26** (0.24–0.26) | 0.26 |
| verify | 566.3 µs | 335.8 µs | **0.59** (0.55–0.59) | 0.55 |
| verify der | 577.1 µs | 364.8 µs | **0.62** (0.56–0.62) | 0.59 |
| point compressed | 27.2 µs | 16.5 µs | **0.61** (0.45–0.61) | 0.49 |
| point uncompressed | 646 ns | 333 ns | **0.51** (0.50–0.53) | 0.53 |
| point add | 37.4 µs | 21.6 µs | **0.58** (0.45–0.58) | 0.58 |
| field mul | 243 ns | 184 ns | **0.75** (0.73–0.76) | 0.74 |
| field invert | 6.7 µs | 3.4 µs | **0.50** (0.48–0.51) | 0.50 |
| random scalar | 138 ns | 36 ns | **0.27** (0.25–0.35) | 0.27 |

## What stays on the stack

Counted as whole copies / longest run / bytes found in all, of 48. Before the
speed work and now: the same whole copies after scalar operations and
inversions (one or two, the arguments themselves), after `ecdh` 0 / 32 / 32 of
the key and one whole copy of the shared secret, after `sign` 0 / 24 / 32 of
the key. Better: nothing of a nonce after `sign`, where all 48 bytes could be
put together. **Slightly worse:** after `mul_base` and `mul_point` 32 of the
key's bytes are found in runs of 8, where 24 were (blood/p256's speed work had
the same change).

Why, found in blood/p256 (`p256.md`, "Why the key's residue went from 24 to 32
bytes"): the compiler saves the key across the range check in `scalar_of`,
where no wipe reaches it. `p384-offers/key-not-returned.patch` removes it as
there: the key is written into a variable that the caller wipes. Of 48 bytes:

| Key left on the stack | main | with the patch |
|---|---|---|
| `mul_base`, `mul_point` | 0 / 8 / 32 | 0 / 0 / 0 |
| `ecdh` | 0 / 32 / 32 | 0 / 0 / 0 |
| `sign` | 0 / 24 / 32 | 0 / 0 / 0 |

"main" is x86-64-v3 with Blood's own LLVM; with the patch it is 0 / 0 / 0 in
all four builds. The whole copy of the shared secret after `ecdh` is another
matter and stays. Checks of the patch: Blood's tests 29 of 29, debug and
release; 4,018,230 comparisons, 0 mismatches, with each back end; `check.sh`
in four builds, 76 places, all accepted before; median speed ratios the same.
Broken copies were not run. It applies to main, and on top of
`signed-windows.patch`.

**Correction, as for P-256** (`p256.md`, "Correction: signing does leave values
that give the key"): the search did not cover the products of signing. It does
now. Main, all four builds, after `sign`: **r d and z + r d whole, 48 of 48
bytes, in Montgomery form**; with the signature each gives the key. In the
registers at the return: nothing of the key or the nonce in any build. After
`ecdh` the whole shared secret stays on the stack, and 8 bytes of it in a
register in three of the four builds.

`p384-offers/sign-frame.patch` (on top of `key-not-returned.patch`; what it does
is said in `p256.md`) leaves nothing of any form searched for after `sign`, on the
stack or in the registers, in all four builds; stack 8.3 KiB for 8.0. The
shared secret after `ecdh` stays. Speed the same (0.26 of
Rust). Blood's tests 29 of 29, debug and release; 4,018,230 comparisons, 0
mismatches; `check.sh`: the five places of `sign_prehash` move to `sign_frame`,
no other change. Four of four broken copies caught. Compared with `@scrub` in
`sign-patch-or-scrub.md`. Both patches reshape the port for
wipes that decision 11 leaves to the compiler's `@scrub`: they need the owner's
word, not only that of the folder's owner.

## Remark: `divsteps`

Its two masks (`zeta` below zero, g odd) are made of secrets and not hidden
from the optimiser, as the last sign is. No build makes a branch of them
today; blood/p256 hides both. The owner of the folder may want the same; `harness/ct/check.sh p384 <dir>` and
`branch_budget.py` fail if a branch appears.

## Offered: signed windows for k P

`p384-offers/signed-windows.patch` replaces `mul` alone: 97 digits from -8 to
8, a table of eight instead of sixteen, four doublings at a time in Jacobian
coordinates (`times_16`), as in blood/p256. Same bytes, same exports. Ratio to
Rust, three passes with the machine to itself, main and the patch:

| Operation | main | with the patch |
|---|---|---|
| k P | 0.52–0.53 | 0.37–0.41 |
| ECDH | 0.52–0.53 | 0.37–0.42 |
| verify | 0.58–0.59 | 0.43–0.49 |
| verify, DER | 0.61–0.62 | 0.47–0.52 |
| sign | 0.25–0.26 | 0.26 |

Blood tests 30 of 30 with one added (k P against bit-by-bit multiplication for
476 scalars at the edges of digits and limbs, and for the identity);
`harness/ct/check.sh`: the same 76 places in four builds, all accepted.
The differential against Rust: 4,018,230 comparisons, 0 mismatches, 16 of 16
tests (all this on 030956a with the patch; it applies to e9f45fc unchanged). Not
run on it: the broken copies. The patch is the other session's to take
or refuse; blood/p384 is under Rust's time without it.

## How to rerun

    harness/ct/check.sh p384 <work dir>
    harness/ct/run.sh p384 <output dir> [library dir]
