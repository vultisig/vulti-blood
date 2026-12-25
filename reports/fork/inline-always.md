# Small functions called instead of inlined

Linux x86-64, 2026-12-25. **Solved, fixed on `vulti/inline-copies` (f4f337bd).** Nothing sent upstream.

Blood hands LLVM a release as several units. A function from another unit can be inlined only if Blood puts a
copy of its body in the caller's unit; otherwise LLVM sees a declaration and has to call. Both faults are in how those copies are
chosen. Neither gives a warning, though `docs/guide/perf.md` says `@inline(always)` "forces".

| | Fault 1 | Fault 2 |
|---|---|---|
| Seen as | passkey's JSON 19% slower on the fork than on stock | `fmul` calling `row` and `add_row` 12 times in blood/shares |
| Where | only after 0.0.22, on `dev` | 0.0.22 too |
| Cause | one budget for copies: `@inline(always)` functions are served first, and with big ones in the unit the tiny `@inline` helpers get nothing | copies are attached function by function, five calls deep. One reached at the last step is attached without what *it* calls, and is then skipped for every later function |
| Fix | the tiny helpers have a budget of their own | follow the chain to its end; the set is already chosen and finite |
| Result | 865 to 717 ns (stock 731) | 12 calls to 0 |

My first report on fault 2 blamed a size budget of 768 operations. That was wrong: raising it changed another unit, not `fmul`'s.

Tests: the four of the selection file pass; one of them had pinned the shared budget and was changed to the new
rule. A new one follows a chain of seven. The rest of `direct_tests` ran out of memory here as one file; its
tests of these functions pass.

For the ports, until this is in a released compiler: look at the library (`objdump -dr lib.a | grep 'name\$'`), and write a hot
helper out in its caller, as e9f45fc did. `--lto` also inlines them, but see `dropped-wipe.md`.
