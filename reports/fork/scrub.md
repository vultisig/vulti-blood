# scrub: wipes that actually remove secrets (Blood compiler fork)

Branch `vulti/scrub` (pushed), cut from `dev` at 589866c1. Measured on Linux x86-64, clang 18.1.3, seed compiler 0.0.22.

## State

`@scrub` on a function zeroes its stack frame and the caller-saved registers when it returns. It **builds, its tests pass here, and it removes the copies in real ports**, provided every function that holds the secret is marked. Not done: wiping the source of a move by itself (Part 1), and `volatile_zero` on `Copy` structs.

Commits after the first WIP commit (fa39c17): 4cb6e22 tests check and pass; e9efa49 wire bytes pinned; c5157ee **bug fix**: a scrubbed function returning a scalar gave invalid IR (`ret noundef i64`); a52bcf0, e4626c2 and the last one, docs in `skills/blood/references/language.md`; bb54d2f removes `wip-scrub-handoff/`.

## Build

`blood build --dev blood.drive.main`: succeeded, 393 s, and 137 s after the fix. One earlier attempt was killed for memory (exit 137) and rerun. The last compiler was built from the tree of c5157ee; later commits touch docs and one test only.

## Tests

| File | Passed |
|---|---|
| `llvm/llvm_scrub_tests` | 4 of 4, as committed |
| `drive/scrub_e2e_tests` (new: every return shape, source to IR) | 1 of 1 at 7586d8da. **It failed from f5fd94bb to 6a1067b6**: it pinned the old wrapper's text and I had not run it again |
| `codec/tests/codec_function_tests` | 24 of 24 |
| `resolve/items_more_tests` | 66 of 66 |
| `print/items_tests` | 67 of 67 |
| `bir/bir_ops_tests` | 12 of 12 |
| `bir/views_wire_tests` | 17 of 17 |
| `bir/bir_tests` | 21 of 21, after updating two pinned byte strings |

- Three of these five need a clang. They use `ir_judge_any_cc()`: clang 23 if there is one, else the clang on `PATH` (18 here); with neither they fail, they do not skip. `ir_judge_cc()` and every older test are unchanged. **Nothing here has been judged by clang 23.**
- `BIR_FN_COST` needed no test change: the test reads the constant. The value 104 is right (one more bool in `BirFunction`), the derived-cost test passes. What did need new pins was `bir_tests` (envelope 256 to 257 bytes).
- 12 further files (llvm, bir, codec, emit, resolve; 226 tests): 176 passed, 50 failed. Unmodified `dev`: 178 passed, the same 48 failed (all want clang 23). The 2 extra were the pins, fixed since.
- 5 further files (skill drift, identity drift, stage unit, IR cache, unit keys; 103 tests): 100 passed, 3 failed, the same 3 on `dev` (the install snippet, and two that want clang 23).
- New for the registers: a test fills `zmm16`-`31` and the masks and looks after the call. With the test of the wipe's edge `llvm_scrub_tests` is 6 of 6 with clang 18. Not with clang 23.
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

**One was missing for seal: `vs_reshare_part`.** With the passkey session's middle list, today's `blood/seal`, b15c6dbe, static library, built-in LLVM:

| `reshare_part` | whole copies / words of `k_me` (limbs) |
|---|---|
| no marks | 0 / 0 (one word of a coefficient) |
| middle list, export unmarked | **1 / 4** |
| the export marked too | **0 / 0** |

Marking everything below an unmarked export left more than marking nothing. `pq_share.reshare_part`
is inlined here; mark it too in case it is not one day (also 0). Looked for: `k_me`, its Lagrange multiple and the coefficient. With both marks the
other nine operations leave 0 and the port's tests pass, 16 of 16. **Keep the mark on `random_scalar`**: without it the passkey session
found a whole coefficient after `deal` and `reshare_part`.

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

### cosign's other operations (reports/crypto/cosign.md, "What is left behind")

**0 left in all six rows of the harness's table, with the marks.** Whole copies / longest run / different bytes,
10 sets of secrets. "Stock" is Blood 0.0.22, "fork" the same port built with the fork compiler, both without marks.

| Operation | Secret (its bytes) | Harness's file, Blood | Stock, this search | Fork, no mark | **Fork, marked** |
|---|---|---|---|---|---|
| enroll_part, both ids | key share, Montgomery (48) | 2 / 48 / 48 | same | same | **0 / 0 / 0** |
| | share of k, limbs (32) | 1 / 32 / 32 | same | same | **0 / 0 / 0** |
| | share of k, Montgomery | 3-4 / 32 / 32 (higher id 3) | 3 / 32 / 32 | 3 / 32 / 32 | **0 / 0 / 0** |
| | Lagrange x key share, Montgomery | 1 / 48 / 48 | same | same | **0 / 0 / 0** |
| | Lagrange x share of k, Montgomery | 1 / 32 / 32 | same | same | **0 / 0 / 0** |
| | x of the part, Montgomery | 2 / 48 / 48 | same | same | **0 / 0 / 0** |
| | k of the part, limbs | 1 / 32 / 32 | same | same | **0 / 0 / 0** |
| | k of the part, Montgomery | 3 / 32 / 32 | same | same | **0 / 0 / 0** |
| enroll_finish | new share, limbs | 1 / 48 / 48 | same | same | **0 / 0 / 0** |
| | new share, Montgomery | 3 / 48 / 48 | same | same | **0 / 0 / 0** |
| | its share of k, Montgomery | 3 / 32 / 32 | same | same | **0 / 0 / 0** |
| seal_part | x of the part, Montgomery | 2 / 48 / 48 | same | same | **0 / 0 / 0** |
| | k of the part, Montgomery | 2 / 32 / 32 | same | same | **0 / 0 / 0** |
| | ephemeral scalar, limbs | 1 / 32 / 32 | same | same | **0 / 0 / 0** |
| | agreed x, Montgomery | 1 / 32 / 32 | same | 2 / 32 / 32 | **0 / 0 / 0** |
| | agreed y, Montgomery | not looked for | 2 / 32 / 32 | 1-2 / 32 / 32 | **0 / 0 / 0** |
| open_part | x of the part, Montgomery | 2 / 48 / 48 | same | 3 / 48 / 48 | **0 / 0 / 0** |
| | x of the part, limbs | 0 | 0 | 0 / 0-8 / 0-16 | **0 / 0 / 0** |
| | k of the part, limbs | 2 / 32 / 32 | same | same | **0 / 0 / 0** |
| | k of the part, Montgomery | 3 / 32 / 32 | same | 4 / 32 / 32 | **0 / 0 / 0** |
| | agreed x, Montgomery | 1 / 32 / 32 | same | same | **0 / 0 / 0** |
| | agreed y, Montgomery | not looked for | 1 / 32 / 32 | same | **0 / 0 / 0** |
| prove_holds (again, with these marks) | key share, nonce, challenge x share | as above | same, but nonce limbs 0 / 8-9 / 32-33 | same as stock | **0 / 0 / 0** |

- **The search agrees with the harness.** Stock Blood gives its counts, with two differences: the share of k is 3 where the file
  says 3-4, and one more byte of the nonce matches in some sets. The inputs are other random numbers. The fork's unmarked build leaves a
  little more in `seal_part` and `open_part`; why was not traced.
- Also looked for, and found in no build: the masks, minus the masks, their seed, the parts' x and k in
  `enroll_finish`, the part's text, every scalar as hex text, the cipher key and the HKDF prk. In all
  141 forms over the six rows; 34 are found without marks, 0 with.
- **Answers: right 60 of 60 in every build**, checked against arithmetic in Python, not only against each other (the sealed part
  is the exact bytes another ChaCha20-Poly1305 makes). The three controls pass in every run.
- The port's own tests: 5 of 5 with the marks, 5 of 5 without.
- `BLOOD_RELEASE_CC=clang`: 34 forms without marks, 0 with.

Cost, fork compiler, 25 runs in turns, both build locks held (load 3.0 falling to 2.0, so not idle):

| Operation | best, no mark | best, marked | ratio | medians | ratio |
|---|---|---|---|---|---|
| enroll_part | 57.1 us | 58.5 us | 1.03 | 57.3, 58.8 | 1.03 |
| enroll_part, higher id | 57.1 us | 58.6 us | 1.03 | 57.4, 58.8 | 1.02 |
| enroll_finish | 1213.6 us | 1276.4 us | 1.05 | 1238.2, 1297.3 | 1.05 |
| seal_part | 287.7 us | 308.3 us | **1.07** | 288.3, 310.5 | 1.08 |
| open_part | 62.6 us | 64.2 us | 1.03 | 63.2, 64.6 | 1.02 |
| prove_holds | 402.3 us | 423.1 us | 1.05 | 405.5, 427.0 | 1.05 |

- `open_part` is without the device's own work: the host hands over an answer worked out before.
- The marks are those of `prove_holds` and, for the P-256 half, the same ones again (`kept256.py` makes its scrubbed
  `mmul` and `madd`), plus the functions of the parts, the JSON writers and the sealing. `d11.sh` lists every one.
  They were chosen by reading and gave 0 at the first build; nobody tried fewer.
- Not looked for: registers, the heap, products before their reduction mod n. Not run: arm64, the Rust side (vulti-core is not on this machine).
- Done on a copy (`cs_mid2`); `blood/cosign` is unchanged. Scripts: `cs2.c`, `cs2.py`, `d11.sh`, `d12.sh`, `stock.sh`, `kept256.py`, `time3.py`.

**Wipe helpers that LLVM drops** (`dropped-wipe/pkg`, `--release`): with `@inline(never)` only the call to `wipe_kept` survives; with `@scrub` the calls to `wipe_plain`, `wipe_slice` and `wipe_kept` all survive.

## Registers

The passkey session found the key in `ymm16` and up after `json`, with every mark in place. **Confirmed,
and fixed.** `@scrub` left register clearing to LLVM, which clears what the build's CPU level names. glibc
picks its `memcpy` by the CPU it runs on, and with AVX-512 that is `ymm16` to `ymm31`. Distinct bytes of the key
(hex, of 64) at the very return of `json`, all marks on: 64 before, 0 now.

| At the return, x86-64 | First version | Now |
|---|---|---|
| general registers | cleared | cleared |
| `xmm0`-`15`, to their full width | low 128 bits in a plain x86-64 build | cleared, unless one carries the result |
| `zmm16`-`31` | **left** | cleared when the CPU has AVX-512 and the body calls out |
| masks `k0`-`k7` | cleared | cleared as `zmm16`-`31` are (left between fceb58a6 and 6a1067b6, wrongly: see below) |
| x87, MMX, AMX | x87 and MMX cleared | left: no code here uses them, and it cost 2.4 ns a call |

**The masks: my reason for leaving them was wrong.** "A bit for each byte compared, never the bytes" is the trouble:
after a marked function that compares a secret `str` with a guess, glibc's `memcmp` leaves in `k1` which bytes of the guess
were right. The passkey session found it; reproduced with its `harness-passkey/scrub/probe`: 200 of 200 secrets
at all six lengths on 6a1067b6, **0 of 200 now**, static and shared library.

**The wipe below the frame.** The 64-byte loop could write up to 56 bytes below the body's stack pointer, which
may be a guard page. It now stops exactly there. Tested with frames of 1 to 40 words. Both tests fail (code 14) when the
old behaviour is put back.

A build for AVX-512 itself (`x86-64-v4`) clears these registers after bodies that call nothing too. Only its emitted text is tested.

On arm64 the upper halves of `v8`-`v15` are cleared too; `x18` and the SVE predicates are not. **No arm64
code was run.**

## What it costs now

Marked passkey JSON was at 1.26 of Rust and `folds` at 1.25. Two causes, both dealt with:

1. **Unmarked code was slower than on stock, 0.87 to 1.03 of Rust. Not our branches: upstream.** Between
   0.0.22 and the `dev` we forked, a change to how release units copy small functions left tiny `@inline` helpers out
   (`hex_nibble`, `hex_digit_lower`): called, not inlined. Fixed on `vulti/inline-copies`: 865 to 717 ns; stock
   takes 731.
2. **The wrapper.** It wiped 8 bytes a turn, now 64. It cleared the vector registers twice over and the x87
   stack. It asks about AVX-512 only when the body calls out. It wiped only the depth used from the start.

| | No marks | Marks | | Of Rust's time |
|---|---|---|---|---|
| passkey JSON | 0.73 us | 0.80 us | 1.10 | about 0.96 |
| passkey `folds`, 100 logins | 60.7 us | 63.4 us | 1.05 | about 0.91 |
| passkey `assert` (older source) | 160 us | 162 us | 1.01 | |
| cosign `prove_holds` | 402 us | 406 us | 1.01 | about 0.78 |
| seal: seal, open_secret, public_of_secret | 298, 311, 145 us | 310, 319, 149 us | 1.04, 1.03, 1.03 | about 0.99 for sealing and opening |
| seal: open_shared, interpolate | 33, 30 us | 33, 30 us | 1.01 | |
| seal: random_scalar, deal, sum | 0.16, 1.19, 0.36 us | 0.17, 1.50, 0.62 us | **1.07, 1.26, 1.74** | |

`vulti/all`, best of 12 runs in turns, the same source with and without marks (`scrub-demo/fair.sh`). **The
last column is worked out, not measured**: the ports' reported stock ratios times my times. Rust was not run here.

A marked call still costs about 4 ns and is never inlined, so sub-microsecond functions made of small marked calls
pay most. Mark the function above instead, where it holds the same secrets.

These numbers replace the costs given further up, which are of the first version.

**Since then** (`vulti/all` b15c6dbe, masks cleared and the exact wipe): about **3% more on JSON and 1.5% on `folds`**, medians
over 16 random orders of the functions in the finished program (835 to 860 ns, 62.6 to 63.6 us). Order alone moves the same code
by 3% either way: the 0.80 us above was a lucky one. The passkey session then measured this
commit against Rust, one order: JSON 1.02 with 62 marks and **0.87 with 33**, `folds` 1.08 and **0.96**; stock 0.88 and 0.99. My
estimate for `folds`, 0.91, was too low. In a shared library, one order: 871 ns and 72.5 us, unchanged. The other rows were not run again.

With the new wrapper seal's nine operations and passkey's seven calls leave 0, the ports' own tests pass with the marks (16, 22, 5),
and cosign was run for `prove_holds` only (0).

| marked passkey | fast order | median | slow order |
|---|---|---|---|
| JSON, 6a1067b6 | 811 ns | 835 | 861 |
| JSON, b15c6dbe | 843 | 860 | 879 |
| `folds`, 6a1067b6 | 61.4 us | 62.6 | 64.4 |
| `folds`, b15c6dbe | 62.1 | 63.6 | 64.8 |

## A forgotten mark

An ELF `--emit staticlib` build on `vulti/all` now **warns**, and names every Blood function that a `@scrub` body still calls
and that has no mark. It reads the finished object files, so it knows what was really inlined. Tried on the passkey
session's case, `sign_with` unmarked and not inlined: named. The fully marked copy names some 40 functions, most of which
never see the key.

**What it cannot see:**

- whether a secret reaches the function: it names all of them. A rule about types would miss secrets in plain integers;
- calls through a pointer, and what a named function calls in turn: mark it and build again;
- a function that was inlined this time and will not be next time: it warns when that happens;
- std functions: counted, not named, since std cannot carry the mark yet;
- builds for Apple and Windows, and programs or shared libraries.

**Too noisy to be read**, says the passkey session: the right line stood among 29. A mark for "gets no secret", or a list of
accepted names, would let a clean build be silent. Not built: it is new syntax, so for the owner. Until then,
compare the warning with the last build's.

## Limits

Each was tried on `vulti/all`, with marked passkey unless it says otherwise.

| Not cleared | Shown |
|---|---|
| a trap: no wrapper returns | confirmed: a trap in `sign_with` leaves the whole key on the stack, 32 of 32 bytes |
| the heap | confirmed: a freed 4 KiB buffer still holds the secret, 2 copies. Passkey wipes its own buffers |
| functions that are neither marked nor inlined | confirmed on seal ("all holders" above leaves words) |
| `--opt 0` with marks: **not supported** | confirmed: the whole key, on the stack. Small helpers are real calls there |
| `--opt s` and `z` with marks: **not supported** | confirmed, less: 8 bytes after `cose` (s), 32 after `json` (z). Clean at 1, 2 and 3 |
| the dynamic linker, on the **first** call of a libc function | **new**: it saves the vector registers on the stack to look the name up. 16 of the 64 hex digits stayed. Gone with `LD_BIND_NOW=1`. **Link with `-z now`**; the docs of the static library say so now |
| the returned value, arguments passed on the stack | by design; not tried |

- std cannot use the new syntax until the seed compiler is repinned.
- 64-bit native targets only; a wasm build of a `@scrub` function is refused.
- The searches find verbatim copies for one key.

## Open

- Judge the three tests that need a clang with clang 23.
- FROST `commit` and HChaCha20: not run. shares, sharing, actlog: not run.
- Whether the marks can be fewer; whether a new port change brings a copy back (rerun the search after every change).
- Part 1: wiping the source of a move automatically. `@scrub` covers it when the function that held the source is marked.
- `volatile_zero` on `Copy` structs of named fields.
- A test that volatile stores survive `--opt 3 --lto full`.
- Upstream issue text.
