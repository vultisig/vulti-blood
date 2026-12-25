# What signing leaves behind (P-256, P-384, FROST): the patches or `@scrub`

EXPERIMENT, 2026-12-25, for the owner's choice under decision 11. Nothing here
ships and no cryptographer has reviewed it. No port was changed.

## In short

- **Today, on the stock compiler, all three leave values that give the key**
  (FROST: the key share) on the dead stack after every signature.
- **The patches clear the stack on the compiler in use today.** Left then: the
  nonce in registers for P-256 in the x86-64-v3 builds, and 8 bytes of
  lambda c s in a register for FROST.
- **`@scrub` with complete marks leaves nothing,** but needs the fork, and a
  missing mark is not reported.
- **Patch and `@scrub` together leave nothing, with two marks** (`sign_prehash` or
  `sign`, and `sign_frame`), and cost no speed. The patch covers the stack of
  functions nobody marked, `@scrub` the registers.
- None of them helps after a trap.

| What is left | P-256 | P-384 | FROST `sign` |
|---|---|---|---|
| Now | r d, z + r d whole; nonce whole in registers (v3) | r d, z + r d whole; 32 of the key's 48 bytes (v3); 16 of 1 / k for some keys | **rho e, lambda s, lambda c s whole**, the last also divided by R; 8 of d + rho e; 8 of lambda c s in a register |
| Patch | nonce whole in registers (v3) | nothing | 8 of lambda c s in a register |
| `@scrub`, the signing function alone | nothing | 24 of z + r d; 16 of 1 / k for some keys | 8 of d + rho e |
| `@scrub`, all holders | nothing | nothing, since `invert_n` is marked too | nothing |
| **Patch and `@scrub`, two marks** | **nothing** | **nothing** | **nothing** |

| Speed of signing, of Rust's time | P-256 | P-384 | FROST |
|---|---|---|---|
| Now | 0.28 | 0.26 | 0.47 |
| Patch | 0.29 | 0.26 | 0.46 |
| `@scrub`, the signing function alone | 0.29 | 0.25 | 0.46 |
| `@scrub`, all holders | 0.33 | 0.28 | 0.47 |
| Patch and `@scrub`, two marks | 0.29 | 0.26 | 0.46 |

Apart from "all holders" in P-256 the ranges of the passes overlap.

"Patch" is `p256-offers/sign-frame.patch`; for P-384
`p384-offers/key-not-returned.patch` with `p384-offers/sign-frame.patch`; and
`frost-offers/sign-frame.patch`. All are offered, none is applied. In `passkey`
(scratch copies) the P-256 patch leaves the nonce in registers only, `@scrub`
nothing; today's code leaves key, nonce and both products whole.

## FROST

z = d + rho e + lambda c s, with z, rho, lambda and c public. So lambda s and
lambda c s each give the key share s, and rho e gives the binding nonce e. The
sshroot session found them in `sign_share` and `cosign`; they are left by
`frost.sign` itself.

Looked at when `frost.sign` returns, for d, e, s, rho e, d + rho e, lambda s and
lambda c s, each as it is and divided by the Montgomery R, in 8-byte words and
in the 52-bit limbs dalek uses. At the return of the harness's own export `vf_sign`
both nonces are found whole besides: its test-only way of taking nonces as bytes
leaves them, not `sign`.

**Rust's `frost-ed25519` leaves more,** at the return of the harness's Rust `sign`,
which first reads its inputs from bytes: the signing share 3 times, the hiding
nonce 2 and the binding nonce 3 times, d + rho e once, lambda s and lambda c s
once each as 52-bit limbs, all whole, for six of six keys. Which of the copies of
the share and the nonces are the crate's and which the wrapper's was not
separated. Nothing in registers.

The patch was not tried in `sshroot`. Its own frames, and `commit`, are not
covered by it.

## How it was measured

- **Search:** `harness-ct/tools/at_return.py`, at the very instruction the call
  returns to: 64 KiB of stack filled with a pattern before, and the general
  and vector registers, zmm16 to zmm31 among them. Looked for: key, nonce, r d,
  z + r d, 1 / k, each as bytes, limbs and Montgomery limbs; 8 bytes in a row
  count. Not looked at: the heap, mask registers.
- **Runs:** six keys, four builds (x86-64-v3 and plain x86-64, Blood's LLVM and
  clang). One key was not enough: the 1 / k left on P-384 shows for two keys
  of the five added.
- **All rows through the fork's compiler,** `vulti/all` at f5fd94b, for the same
  footing. "Now" and "the patches" with stock 0.0.22 gave the same for the first key.
- **Marks** (`sign-scrub/mark.py`), chosen by reading. All holders: 15 functions
  for P-256, 16 for P-384, 10 for FROST. P-384 had 14 at first, and 16 bytes of
  1 / k stayed in the plain x86-64 builds: `invert_n` was missing. It and
  `invert_p` were added together.
- **Speed:** `vct speed sign`, 64 sets of inputs, median of 5 passes, x86-64-v3,
  Blood's LLVM, all from the fork's compiler. Stack, KiB, now / patch / two
  marks with the patch: P-256 4.0 / 6.2 / 6.2, P-384 8.0 / 8.3 / 8.3, FROST 9.9 /
  12.2 / 12.2 (Rust 3.1, 6.2, 12.7).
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
| P-384 `@scrub`, the first 14 marks | `81620bbca15428cf` | `f8913aecd593c140` |
| passkey on P-256 now | `9fa6a5bafa2c241b` | `3413e68a49a53950` |
| passkey, patch | `958a5161405e6895` | `1e63bf5889706fbb` |
| passkey, `@scrub` frame | `f5515b59fe72a4a6` | `5463c670f0e472e6` |
| passkey, `@scrub` holders | `736415118c409702` | `3843cdad1d250d26` |
| P-256, patch and two marks | `48862dbad4cf808c` | `17daf15edd9f59c1` |
| P-384 `@scrub`, all holders with `invert_n` | `6f5e5503dbf7ce98` | `1b6ff40cbcfa9cf0` |
| P-384, patches and two marks | `1180ba16592b442a` | `14cdb3c865e3a6b0` |
| FROST now, fork | `b911cbf9db695b83` | `1c3801b6b811feaf` |
| FROST patch, stock | `13cd7342ab40ff55` | `ad794bbf296e890a` |
| FROST `@scrub`, `sign` alone | `b207dbb85d30afd5` | `4e42295492eba5df` |
| FROST `@scrub`, all holders | `6bf6a67a602554ef` | `2043740f33380015` |
| FROST, patch and two marks | `3a07b25a4fdf0bc4` | `7a25451dc49768fa` |

## Same answers

| | Comparisons with Rust | Mismatches | Broken copies |
|---|---:|---:|---|
| P-256 patch | 3,978,311 | 0 | 5 of 5 caught |
| P-384 patches | 4,018,230 | 0 | 4 of 4 caught |
| FROST patch, each back end | 2,580,000 | 0 | 8 of 8 caught, 1 by Blood's tests alone |
| FROST, each marked copy, and patch with marks | 258,000 | 0 | not run |
| P-256 and P-384, patch with two marks | 397,891; 401,853 | 0 | not run |
| P-256, each marked copy | 397,891 | 0 | not run |
| P-384, each marked copy | 401,853 | 0 | not run |

## For the owner

1. May the patches go in now, before `@scrub`? They reshape the ports for a
   wipe, which decision 11 rules out. They would not be undone later: with them
   `@scrub` needs two marks in place of 10 to 16.
2. Keep `scalar_into` in P-256 (205e282), the same kind of change, already in?
