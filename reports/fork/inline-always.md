# `@inline(always)` not honoured: `row` and `add_row` in blood/shares

Stock Blood 0.0.22, Linux x86-64. Source: `blood/shares` with `blood/p384` as of the commit before
e9f45fc. **Reproduced and mostly explained; one part is open.** Nothing sent upstream.

**What happens.** `fmul` calls `row` and `add_row` out of line, 6 times each. In `blood/p384` alone they are
inlined.

**Why.** Blood hands LLVM a release as several separate units ("shards"). A function that lives in another
unit can only be inlined if Blood puts a copy of its body in the caller's unit. For the unit that owns
`fmul` it copied `wide_mul`, but only *declared* `row` and `add_row`. LLVM had no body to inline and no way
to complain. Other units did get copies, which is why only this caller suffered. A small package fits in
fewer units, so p384 alone does not show it.

**Which rule leaves them out.**

- Copies are limited by budgets in `compiler/emit/direct/leaves.blood`. The one for chains of
  `@inline(always)` functions is 768 weighted operations per unit, and what does not fit is dropped silently.
- I built a compiler with that budget at 8192. It repaired another unit that lacked `add_row`, so the budget
  is a real cause. **It did not repair `fmul`'s unit**: still 12 calls. A second rule leaves them out
  there, and I did not find it.

**What to do in a port.**

- `--lto thin` or `--lto full` inlines them: 12 calls become 0. But read `dropped-wipe.md` first: full LTO
  deletes more wipes, and `mask-branches.md`'s fix does not reach LTO.
- Or write the body out in the caller, as e9f45fc did.
- Either way look at the library, not the source: `objdump -dr lib.a | grep 'row\$'`.

A constant-time helper marked `@inline(always)` is affected the same way: it is then a call, not a leak.

**For a fix.** `docs/guide/perf.md` says `@inline(always)` "forces". The compiler knows which copies it
dropped, and a warning there would be small. Not written.
