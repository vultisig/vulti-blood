# Where constant time rests on `black_box` (primitives, 2026-12-25)

Blood 0.0.22. Not reported upstream (no contact with upstream Blood).

The primitive ports choose with masks. LLVM may turn a mask made from a
comparison, a sign or a carry back into a branch, and did so in the places
marked **seen**. `black_box` hides the value from it. That is a habit of
today's LLVM and no promise of the language: nothing in Blood says "this value
must not be branched on", and a new compiler version can undo all of it
silently. Each line below is a case for the fork: a way to say it that the
compiler keeps (`secret-lint.md`, `ct-test.md`), or a refusal to compile.

| Place | What is hidden | Why |
|---|---|---|
| `std.crypto.ct_mask_u64`, through `mask_of` in `p256` and `p384`: the last subtraction of every sum and product (`reduce_once`, `msub`), every table read (`mul`, `add_base_digit`), the zero digit, the choice of a square root's sign | a carry, a borrow, "is this entry the digit" | std's own; both the bit and the mask are hidden |
| `lt` in p256 and p384 `mont.blood` | the borrow of a - b | **seen** (arm64 and x86-64): a comparison limb by limb with a branch between the limbs of a secret key |
| `point_eq` in p256 and p384 `scalar.blood` | whether two points are equal | the caller branches on the answer; keeps the comparison itself out of it |
| p256 `mont.blood` `minv`: `s1`, `flip`, `s2` | three signs at the end of the inversion | **seen** (x86-64, both builds): `js`/`jns` on whether a sum was below zero, on the way to the inverse of a secret |
| p256 `mont.blood` `update_de`: `sd`, `se` | the signs of the two companions, each 60 steps | the same kind of mask; not seen as a branch |
| p256 `mont.blood` `divsteps`: `neg`, `odd` | the two choices of a division step | the same; 600 times an inversion |
| p384 `mont.blood` `invert` | the sign of f at the end | **seen** (x86-64, both builds): `select-to-branch.md` |
| p256 and p384 `point.blood` `digit`: `neg` | whether a digit of a secret scalar is below zero | not seen as a branch; it decides y or -y |
| frost `field.blood` `back` | the carry out of 256 bits of every sum | **seen** (x86-64 default build): ten branches in `times_16`, the doublings of a secret multiple |
| frost `edwards.blood` `digit`: `minus` | whether a digit of a secret scalar is below zero | not seen as a branch |
| frost `scalar.blood` `sub_words` | the borrow, which chooses x or x - l | the same kind as `lt` |
| mlkem `mlkem.blood` `differ` | the running difference of two ciphertexts | keeps the loop going to the end |
| mldsa `field.blood` `norm_exceeds` | whether any coefficient is too large | the caller branches on the answer, which is public; keeps the loop out of it |

p384's `divsteps` makes the same choices as p256's without hiding them; no
branch was seen in any of the four builds below.

**The test.** `harness-ct/check.sh <port> <work dir>` builds a port four ways
(default processor and plain x86-64, each with Blood's own LLVM and with
clang), runs every operation under valgrind with the secrets marked undefined,
and fails if a branch or an address depends on them in a place that
`harness-ct/accepted/<port>.txt` does not name. With
`black_box` taken out of `back` (frost) it fails in both builds for the
default processor (6 places in `times_16`), and with it taken out of the three
signs of `minv` (p256) in all four (2 places). So clang makes these branches
as Blood's own LLVM does. `harness-ct/tools/branch_budget.py` (p384) is the
static counterpart: it counts the branches of each function.

What it does not see: a branch the four compilers did not make, arm64, and
operations or paths that `harness-ct` does not call.

**A minimal case** was looked for and not found, here as in
`select-to-branch.md`: sums mod 2^255 - 19 alone in a function, four in a row,
compile to `setb`/`lea` and no branch. It takes the surrounding function.
