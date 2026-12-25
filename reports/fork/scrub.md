# scrub: wipes that actually remove secrets (Blood compiler fork)

Branch `vulti/scrub` (pushed), cut from `dev` at 589866c1. Measured on Linux x86-64, clang 18.1.3, seed compiler 0.0.22.

## State

`@scrub` on a function zeroes its stack frame and the caller-saved registers when it returns. It **builds, its tests pass here (two of them only with clang 18, see below), and it removes the copies in real ports**, provided every function that holds the secret is marked. Not done: wiping the source of a move by itself (Part 1), and `volatile_zero` on `Copy` structs.

Commits after the first WIP commit (fa39c17): 4cb6e22 tests check and pass; e9efa49 wire bytes pinned; c5157ee **bug fix**: a scrubbed function returning a scalar gave invalid IR (`ret noundef i64`); a52bcf0, e4626c2 and the last one, docs in `skills/blood/references/language.md`; bb54d2f removes `wip-scrub-handoff/`.

## Build

`blood build --dev blood.drive.main`: succeeded, 393 s, and 137 s after the fix. One earlier attempt was killed for memory (exit 137) and rerun. The last compiler was built from the tree of c5157ee; later commits touch docs and one test only.

## Tests

| File | Passed |
|---|---|
| `llvm/llvm_scrub_tests` | 4 of 4 with clang 18 (temporary edit, reverted); **2 of 4 as committed on this machine** |
| `drive/scrub_e2e_tests` (new: every return shape, source to IR) | 1 of 1 with clang 18 (same edit); **0 of 1 as committed here** |
| `codec/tests/codec_function_tests` | 24 of 24 |
| `resolve/items_more_tests` | 66 of 66 |
| `print/items_tests` | 67 of 67 |
| `bir/bir_ops_tests` | 12 of 12 |
| `bir/views_wire_tests` | 17 of 17 |
| `bir/bir_tests` | 21 of 21, after updating two pinned byte strings |

- The three failures as committed say `no clang to judge emitted IR with`: the repo accepts only clang 23 or newer as judge on Linux and this machine has 18. That rule was not weakened. **Nothing here has been judged by clang 23.**
- `BIR_FN_COST` needed no test change: the test reads the constant. The value 104 is right (one more bool in `BirFunction`), the derived-cost test passes. What did need new pins was `bir_tests` (envelope 256 to 257 bytes).
- 12 further files (llvm, bir, codec, emit, resolve; 226 tests): 176 passed, 50 failed. Unmodified `dev`: 178 passed, the same 48 failed (all want clang 23). The 2 extra were the pins, fixed since.
- 5 further files (skill drift, identity drift, stage unit, IR cache, unit keys; 103 tests): 100 passed, 3 failed, the same 3 on `dev` (the install snippet, and two that want clang 23).
- `blood check` on all touched files: ok. `blood lint`: exit 1 from 7 warnings (`is_and_fallthrough`, `unwired_export`), all on definitions this branch did not add; lint was not run on `dev` to compare.
- The whole test suite was not run.

## Does it remove the copies?

Method: that of `harness-seal/src/bin/secrets.rs residue` (paint 256 KiB of stack, run, search), rewritten as a C host, because the Rust harness needs vulti-core, which is not on this machine. Scripts and raw results: `scrub-demo/`. The controls pass. Absolute "before" counts therefore differ a little from seal.md. The runs were made by the main session with these scripts. Outputs are identical in every build. Cells are whole 32-byte copies / 8-byte words, added up over the secrets and their forms (bytes, limbs, Montgomery).

blood/seal:

| Operation | no mark | returners only | exports only | all holders | also the arithmetic |
|---|---|---|---|---|---|
| seal | 5 / 20 | 3 / 13 | 5 / 20 | 0 | 0 |
| open_secret | 3 / 13 | 3 / 13 | 1 / 7 | 0 / 1 | 0 |
| open_x | 2 / 8 | 2 / 8 | 2 / 8 | 0 | 0 |
| open_shared | 2 / 8 | 2 / 8 | 0 | 0 | 0 |
| public_of_secret | 0 | 1 / 5 | 0 | 0 / 1 | 0 |
| random_scalar | 2 / 8 | 2 / 8 | 0 | 0 | 0 |
| deal | 1 / 6 | 1 / 4 | 0 / 2 | 0 | 0 |
| sum | 1 / 4 | 1 / 4 | 0 | 0 | 0 |
| interpolate | 1 / 7 | 2 / 8 | 0 / 4 | 0 | 0 |

blood/passkey, `assert`:

| | no mark | `secret_of` only | all holders | also the arithmetic |
|---|---|---|---|---|
| private key, limbs | 1 / 8 | 1 / 4 | 0 | 0 |
| nonce, limbs | 0 / 1 | 0 / 1 | 0 / 1 | 0 |
| nonce, Montgomery | 0 / 1 | 0 / 1 | 0 / 3 | 0 |

**Return by value: `@scrub` on the returning function alone does not close it.** The returned value is written into the caller's frame, which belongs to the caller; it stays there until the caller itself is scrubbed. Marking `secret_of` left one whole copy of the key; marking the returners in seal left whole copies in nearly every operation. Marking the callers up to the export as well leaves no whole copy; what remains then is single 8-byte words in the frames of unmarked arithmetic, and marking that too leaves nothing that this check can see.

Which functions carry the mark:

- seal, returners: `Scalar.from_bytes`, `Scalar.limbs`, `random_scalar`, `from_mont`, `to_mont`, `times`, `PublicKey.from_bytes`, `mul`, `to_affine`, `sum`, `interpolate`, `coeff`, `eval`.
- seal, all holders: those, the nine `vs_*` exports tried, `put_shares`, `seal`, `cipher`, `open_with_shared`, `open_with_x`, `open_with_secret`, `PublicKey.of_secret`, `PublicKey.put`, `Scalar.to_bytes`, `limbs_of`, `bytes_of`, `decode`, `decode_key`, `Poly.new`, `Poly.share_for`, `deal`, `set_coeff`, `lagrange_at_zero`.
- seal, arithmetic: `mmul`, `madd`, `msub`, `mpow`, `add`, `double`, `fsqrt`.
- passkey, all holders: `secret_of`, `vpk_assert`, `assert`, `scalar_into`, `sign`, `sign_prehash`, `sign_with`, `drbg_step`, `limbs_of`, `bytes_of`, `to_mont`, `from_mont`, `mul`, `to_affine`. Arithmetic: `mmul`, `madd`, `msub`, `mpow`, `add`, `double`.

These sets were chosen by reading, not reduced to the smallest that works.

### Where the marks belong, and what they cost

The hot field multiplication (`mmul`, `madd`, `msub`) need not be marked. The single words left with
"all holders" are mostly a caller's registers, which an unmarked callee saves in its own frame. Marking the layer
between (`add`, `double`, `mpow`) removes them in seal. Passkey needed one thing more: the nonce's
inversion on a scrubbed copy of `mmul`.

Fastest batch of 8 runs (seal) and 14 runs (passkey), builds in turns, quiet machine, against the same port without marks:

| Operation | no mark | all holders | **holders and the middle layer** | also `mmul`, `madd`, `msub` |
|---|---|---|---|---|
| seal | 308 us | 1.01 | **1.03** | 1.49 |
| open_secret | 320 us | 1.00 | **1.06** | 1.43 |
| open_shared | 33 us | 1.01 | **1.03** | 1.00 |
| public_of_secret | 149 us | 1.01 | **1.05** | 1.47 |
| interpolate | 31 us | 1.00 | **1.00** | 1.00 |
| random_scalar | 0.17 us | 1.20 | **1.14** | 1.29 |
| deal | 1.25 us | 1.54 | **1.49** | 1.65 |
| sum | 0.48 us | 1.51 | **1.50** | 1.68 |
| passkey assert | 174 us | 1.02 | **1.06** (with the nonce's inversion) | 1.47 |
| vault3 keys (P-384) | 1061 us | 1.00 | **1.05** | 1.26 |
| forms still found | | seal 2, passkey 2, vault3 1 | **0, 0, 0** | 0, 0, 0 |

- The ports' own tests pass with the bold marks: seal 16 / 16, passkey 22 / 22, vault3 5 / 5.
- Rust was not timed here (vulti-core is not on this machine). Put beside the ports' own reports: seal
  was at 0.95 to 0.96 of Rust's time, so about 0.98 with the marks; open_with_secret at 0.96, so
  about 1.02, just over. Those are products of two measurements, not a measurement.
- Calls under 2 us pay up to half again. These times include the harness's export, which is marked too.
- The machine's clock changes speed; medians vary by up to a third, so the fastest batch is quoted.

**vault3's deep copy** (reports/crypto/vault3.md, item 1): reproduced, a whole copy of the retire
key's P-384 scalar 104 KiB down (the Rust harness saw it at 115). Marks on the exports only: still
there. Marks on the functions of the P-384 path: 0 whole copies, 1 word. With the middle layer: 0.
`@scrub` wipes each marked frame where it lies, so depth does not matter; a fixed overwrite does.

### cosign's `prove_holds` (reports/crypto/cosign.md, "The nonce that `prove_holds` leaves")

The nonce with the public proof gives the key share. Whole copies / longest run / different bytes
of 48, over 10 sets of secrets (a C rewrite of harness-cosign's `residue`; its three controls pass). The unmarked
column is what `residue-linux-x86_64.txt` has for Blood, so the search is the same one.

| Secret | no mark | returners and `prove_holds` | all holders | **and the middle layer** | Rust (their file) |
|---|---|---|---|---|---|
| nonce, Montgomery | 1 / 48 / 48 | 0 | 0 | **0 / 0 / 0** | 0 / 0 / 0 |
| nonce, limbs | 0 / 8 / 32 | 0 / 8 / 8 | 0 / 8 / 8 | **0 / 0 / 0** | 0 / 0 / 0 |
| key share, Montgomery | 2 / 48 / 48 | 2 / 48 / 48 | 0 / 8 / 48 | **0 / 0 / 0** | 0 / 0 / 0 |
| challenge times share, Montgomery | 1 / 48 / 48 | 0 | 0 | **0 / 0 / 0** | not looked for |
| the other plain forms, and the share as JSON text | 0 | 0 | 0 | **0** | |

- **The last secret is new.** The challenge is public, so challenge times share gives the share just as
  the nonce does. Blood leaves it whole today. cosign's harness does not look for it, on either side.
- Outputs identical in all four builds, 10 of 10 (each proof's R checked against the nonce with
  another library). The port's own tests with the marks: 5 of 5.
- Same result with `BLOOD_RELEASE_CC=clang`: before as above, after all 0.
- **Cost: 5%.** 401.7 us without marks, 422.3 with (best of 25 runs in turns; medians 408.2 and
  429.7). All holders alone cost nothing measurable. The report has Blood at 0.77 of Rust's time, so about 0.81
  with the marks (a product, not a measurement).
- Marked: `vco_prove_holds`, `prove_holds`; `KeyShare.secret_scalar`, `from_json`, `key_share_of`, `release`;
  in the P-384 group `times`, `public`, `scalar`, `random_scalar`, `scalar_of_json`; `hex_of`;
  `Scalar.from_bytes`, `limbs`, `add`, `mul`, `wipe`, `times`, `to_bytes`; `to_mont`, `from_mont`, `limbs_of`,
  `bytes_of`, `canon_of`, `lt`, `mpow`; `mul`, `to_affine`, `add`, `double`. `Scalar.mul`, `Scalar.add`, the
  conversions and `to_affine` use scrubbed copies of `mmul` and `madd` (`scrub-demo/kept384.py`).
- Only the stack was searched, on x86-64. Done on a copy; `blood/cosign` and `blood/shares` are unchanged.

**Wipe helpers that LLVM drops** (`dropped-wipe/pkg`, `--release`): with `@inline(never)` only the call to `wipe_kept` survives; with `@scrub` the calls to `wipe_plain`, `wipe_slice` and `wipe_kept` all survive.

## Limits

- Not wiped: frames of unmarked, non-inlined callees (std.crypto's included; std cannot use the new syntax until the seed is repinned); the returned value; arguments passed on the stack; heap; on arm64 x18 and the upper halves of v8 to v15 (from the arm64 prototype).
- A trap skips the wipe.
- 64-bit native targets only; a wasm build of a `@scrub` function is refused.
- The residue check finds verbatim copies in stack memory for one set of inputs. It does not look at registers. Register zeroing is checked only on the assembly in `llvm_scrub_tests`.
- arm64 was not run with the finished compiler.

## Open

- Judge the three tests with clang 23.
- FROST `commit` and HChaCha20: not run. shares, sharing, actlog, and cosign's other four operations: not run.
- Whether the marks can be fewer; whether a new port change brings a copy back (rerun the search after every change).
- Part 1: wiping the source of a move automatically. `@scrub` covers it when the function that held the source is marked.
- `volatile_zero` on `Copy` structs of named fields.
- A test that volatile stores survive `--opt 3 --lto full`.
- Upstream issue text.
