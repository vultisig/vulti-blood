# What P-256 and P-384 signing leave behind: the patch or `@scrub`

EXPERIMENT, 2026-12-25, for the owner's choice under decision 11. Nothing here
ships and no cryptographer has reviewed it. No port was changed.

## In short

| | Now | The patches | `@scrub`, frame only | `@scrub`, all holders |
|---|---|---|---|---|
| Compiler | stock 0.0.22 | **stock 0.0.22** | the fork | the fork |
| P-256, stack | r d and z + r d whole | nothing | nothing | nothing |
| P-256, registers (x86-64-v3) | **nonce whole** | **nonce whole** | nothing | nothing |
| P-384, stack | r d, z + r d whole; 32 of the key's 48 bytes; 16 of 1 / k for some keys | nothing | 24 bytes of z + r d; 16 of 1 / k for some keys | 16 bytes of 1 / k for some keys, plain x86-64 only |
| P-384, registers | nothing | nothing | nothing | nothing |
| passkey's `assert` | key, nonce, r d, z + r d whole; nonce in registers | nonce in registers | nothing | nothing |
| P-256 sign, of Rust's time | 0.29 | 0.29 | 0.28 | 0.33 |
| P-384 sign, of Rust's time | 0.26 | 0.26 | 0.26 | 0.28 |

- **The patches work on the compiler in use today** and stop the worst: values on
  the stack that give the key. They hold inside passkey too.
- **Only `@scrub` clears the nonce from the registers.** With the signature, the
  nonce gives the key.
- **On P-384 the patch leaves less than the marks tried**, which miss some
  function inside the inversion. Marks have to be complete, and nothing says
  when one is missing.
- Neither helps after a trap. The two were not tried together.

"The patches" are `p256-offers/sign-frame.patch`, and for P-384
`p384-offers/key-not-returned.patch` with `p384-offers/sign-frame.patch`.

## How it was measured

- **Search:** `harness-ct/tools/at_return.py`, at the very instruction the call
  returns to: 64 KiB of stack filled with a pattern before, and the general
  and vector registers, zmm16 to zmm31 among them. Looked for: key, nonce, r d,
  z + r d, 1 / k, each as bytes, limbs and Montgomery limbs; 8 bytes in a row
  count. Not looked at: the heap, mask registers.
- **Runs:** six keys, four builds (x86-64-v3 and plain x86-64, Blood's LLVM and
  clang). One key was not enough: the 1 / k left on P-384 shows for two keys
  of the five added.
- **All four columns through the fork's compiler,** `vulti/all` at f5fd94b, for the same
  footing. "Now" and "the patches" with stock 0.0.22 gave the same for the first key.
- **Marks:** frame: `sign_prehash`. All holders: 15 functions for P-256, 14 for
  P-384, chosen by reading (`sign-scrub/mark.py`).
- **Speed:** `vct speed sign`, 64 sets of inputs, median of 5 passes, x86-64-v3,
  Blood's LLVM. Ranges overlap but for "all holders". Stack, KiB: P-256 4.0,
  6.2, 4.0, 4.3; P-384 8.0, 8.3, 8.0, 8.9.
- **passkey:** a scratch copy of `blood/passkey` on each P-256, its own
  `secrets residue` (5 keys) and `notes/at_return.py` (3 keys), both back ends,
  x86-64-v3. Not run in `pairing`. The passkey session tried the patch in a scratch
  copy of its own and found the same.

## Libraries

All `--emit staticlib`, x86-64-v3; SHA-256, first 16 digits.

| | Blood's LLVM | clang 18 |
|---|---|---|
| P-256 now, stock | `db0fddcf2627aed7` | `64902107a096cc99` |
| P-256 patch, stock | `98bcfe6e7190cd19` | `7f745a1b4794d373` |
| P-256 `@scrub` frame | `d44740a9d5872b53` | `7ff0c282ff027bfe` |
| P-256 `@scrub` holders | `c54991ada5aac6dd` | `c11e40a8e5a25876` |
| P-384 now, stock | `f4a48c3884f44e5b` | `69916d605c69ae43` |
| P-384 patches, stock | `eb526b7b564a0fb5` | `162adf589b97dce8` |
| P-384 `@scrub` frame | `15b47ac17539691a` | `4fabdf0d001908f9` |
| P-384 `@scrub` holders | `81620bbca15428cf` | `f8913aecd593c140` |
| passkey on P-256 now | `9fa6a5bafa2c241b` | `3413e68a49a53950` |
| passkey, patch | `958a5161405e6895` | `1e63bf5889706fbb` |
| passkey, `@scrub` frame | `f5515b59fe72a4a6` | `5463c670f0e472e6` |
| passkey, `@scrub` holders | `736415118c409702` | `3843cdad1d250d26` |

## Same answers

| | Comparisons with Rust | Mismatches | Broken copies |
|---|---:|---:|---|
| P-256 patch | 3,978,311 | 0 | 5 of 5 caught |
| P-384 patches | 4,018,230 | 0 | 4 of 4 caught |
| P-256, each marked copy | 397,891 | 0 | not run |
| P-384, each marked copy | 401,853 | 0 | not run |

## For the owner

1. May the patches go in now, before `@scrub`? They reshape the ports for a
   wipe, which decision 11 rules out.
2. Keep `scalar_into` in P-256 (205e282), the same kind of change, already in?
