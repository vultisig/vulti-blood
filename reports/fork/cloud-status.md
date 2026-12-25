# Compiler fork: cloud session status (2026-12-25)

Machine: Linux x86-64, 4 cores, 15 GB. Seed: Blood 0.0.22. Every number here was run in this
session unless it says otherwise. Nothing here ships, and no cryptographer has reviewed it.

## State

| Branch (`vultisig/blood`) | Builds? | Tests run / passed | Demonstrated on | Not done |
|---|---|---|---|---|
| `vulti/secret-lint` | yes | its own file 32 / 32 (first run ever: 19 / 32); attribute resolve, codec and print 3 / 3; neighbouring suites pass; full compiler suite not run | ML-DSA and ML-KEM: 15 places flagged, 7 real (all already known and accepted by the standard), 8 false alarms, no new leak. 14 of 14 removed `declassify`s and 15 of 15 planted leaks refused; 26 of 27 roundabout leaks refused | full suite; machine code is not checked, by design |
| `vulti/emit-ir` | yes | emit_ir 62 / 62, cc 148 / 148 (before a small test cleanup), cli_parse 80 / 80, targets `-k emit-ir` 5 / 5 | **Usable now**, see `read-optimized-code.md`. ML-KEM on Linux x64: the archive's 26 distinct objects are the ones the listing names | final report |
| `vulti/trap-wipe` | yes | std trap_wipe, secret and slab 55 / 55; library end to end 1 / 1 (before the last std change); no clang 23 here, so the judge tests ran with clang 18, unofficially | xchacha, whole copies of key / subkey in memory after a trap: stock 1 / 1, branch with the port unchanged 1 / 1, port using `wipe_array_on_trap` 0 / 0. A port must opt in | paused for scrub. One fix committed but not run; lint; a trap in a program rather than a library |
| `vulti/scrub` | yes, with the fix below | see "scrub, state at 10:35 UTC" | being measured on `seal` and `passkey` | see below |
| `vulti/staticlib` | yes | new tests 11 / 11, neighbours 23 / 23 | ML-KEM: Linux x64 and arm64 and Windows x64 and arm64 archives identical to LLVM's archivers; Linux x64 against Rust: 1,856,000 comparisons, 0 mismatches | Android package build (no NDK here), running on Windows, Intel Mac (its objects do not assemble), lint |

## scrub, state at 10:35 UTC

`@scrub` on a function wipes that call's own stack frame and the caller-saved registers when it
returns. Two compilers matter here: the branch as pushed (e9efa49) and the fix, built but not yet
pushed.

| Shape of the `@scrub` function | Branch as pushed | With the fix |
|---|---|---|
| returns nothing | compiles | compiles |
| returns a number (seen with `u64`) | **fails**: `ret noundef i64 %__scrub_ret`, "expected type" | written, compiler built; test still running |
| returns `bool`, a small or a large struct, or can fail | not tried | one test covers all of them; still running |
| `@inline(..)`, `@cold` or `@intrinsic` beside it; WebAssembly or 32-bit | refused on purpose | same |

Cause: the wrapper copied the attribute `noundef` from the signature into an instruction, where
LLVM does not accept it. No residue count or slowdown exists yet. The first attempt at the counts
failed because the standard library store had been built by the previous compiler; it is being
rebuilt.

By design, not yet measured: the frames of functions it calls are not wiped unless LLVM inlines
them or they are `@scrub` too. A trap skips the wipe.

## Findings for the ports

- **A wipe that is deleted in `--release`** (`dropped-wipe.md`): reproduced. LLVM removes the call
  to a helper that only wipes its own stack. Not a Blood pass. A one-line compiler fix is checked
  in IR only. The issue draft is there, not posted.
- **Secrets returned by value** (`seal`, `passkey`, `sharing`, `actlog`): the before and after
  counts with `@scrub` are being measured, and so is the slowdown it adds on
  `seal` and one more module. Nothing to report yet.

## Notes on the machine

- Two compiler builds at once run out of memory here (a build passes 5 GB resident). They are
  serialised with a lock.
- No Mac: nothing in this session checks macOS, iOS or watchOS output.
