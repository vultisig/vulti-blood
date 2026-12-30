# Why a mask or a carry becomes a branch, and a way to stop it

Linux x86-64, 2026-12-25. Answers the open question of `select-to-branch.md` and `black-box-list.md`: a
minimal case and what a compiler-side guarantee could be. Nothing sent upstream.

## Two LLVM passes, not one

| Seen in | Pass | What it does | Proof |
|---|---|---|---|
| P-256 `minv`, the signs at the end | loop unswitching (at -O3) | `x & mask`, the mask the same in every turn of a loop, becomes a select, then two copies of the loop and one branch on the mask | the branch is in the optimised IR; with `-unswitch-threshold=0`, 4 conditional jumps become 2, both loop counters |
| FROST `times_16`, the ten carries (6 jumps in today's code) | the x86 "cmov conversion" pass | a conditional move in a loop becomes a jump when the condition comes much later than the value | the optimised IR has 1 branch and 6 selects; with `-x86-cmov-converter=false`, 7 jumps become 1 |

That is why the port owners found no small case: both passes look only at **loops**. The same sum or
choice alone in a function is left alone.

p384's branch (step 2 there) looks like the first kind: two paths, one of them loading six limbs. That
source no longer branches in any build I made, so this is not shown.

## Minimal cases

`mask-branches/lib.blood`, conditional jumps per function. Built-in LLVM (20 here) and clang 18 agree,
and so does plain `-march=x86-64`:

| Function | Stock | With the fork | The honest count |
|---|---|---|---|
| `loop_mask`: add m if the secret's top bit is set, 5 limbs | 2: one is `test rdi, rdi; js` on the secret | 1 | 1, a length check |
| `carry_chain`: double mod 2^255 - 19, n times | 4 | 3 | 3, the counter and the checks |
| the same two with `black_box` | 1 and 3 | 1 and 3 | |

## How much `black_box` holds back

All `black_box` taken out of the port's own code (std's `ct_mask_u64` keeps its own), stock against stock:

- FROST: 1 or 2 more branches in each of `scalar.add`, `sub`, `neg`, `mont`, `from_wide`, `lagrange` and
  `mont_sqrs`, 6 in `times_16`.
- P-256: 2 in `minv`, 1 in `mul`. P-384: 3 in the seam's random scalar, nothing in the arithmetic.

With the two passes off, still without any `black_box`: **each of these is back to the count it has
with `black_box`**, with clang and with the built-in LLVM. This counts jumps. It does not show what
each jump depends on.

## Prototype: `vulti/no-mask-branches` 

Release code is compiled with both passes off, in the built-in LLVM and in clang. No syntax, no option.

- Tests: libLLVM, cc, std archive and backing object files, 241 of 241. A new test counts the jumps of a
  masked loop: 1 with the change, 3 with it taken out.
- Cost: none measurable. Twelve runs each way with clang, best against best: seal 0.99 to 1.00 over five
  operations, passkey `assert` 1.00, cosign `prove_holds` 0.99. Medians within 2%.
- LTO builds, a shared library by default, generate their code in the linker. The first version missed those; the
  linker gets the options now (`emit-kinds.md`).
- Not covered: arm64 (its back end was
  not looked at), a libLLVM built without x86 support (it would stop at the unknown option).

## What a guarantee would look like

Turning passes off removes the causes that are known. It is no promise about the next LLVM. I would
combine three things, in this order of worth:

1. **A check on the finished machine code, part of the build.** The only thing that sees every cause.
   Today: `harness/ct/check.sh` (valgrind) and `branch_budget.py`.
2. **The two passes off** (this branch). Costs nothing and needs nobody to remember `black_box`.
3. **`@constant_time` in the source** (`vulti/secret-lint`), so the check knows which functions it is about.

An attribute alone will not do it: I know of none in LLVM 18 or 20 that forbids making a branch from a
select (from memory, not looked up).
I found no way to turn these passes off per function either; the two options are switches for the
whole process. Until 1 is built in, keep every `black_box`.

## Rerun

`bin/clang-ct` in the scripts is `mask-branches/clang-ct`: stock Blood uses it with
`BLOOD_RELEASE_CC=clang BLOOD_CC=<path>/clang-ct` and a cache folder of its own. A path in
`BLOOD_RELEASE_CC` is silently ignored. `cmp2.py` counts jumps per function.
