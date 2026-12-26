# Compiler fork: closing status (2026-12-25)

Use **`vulti/all` at b15c6dbe** in `vultisig/blood`: all eight branches on `dev` 589866c. Nothing here ships, no cryptographer
has reviewed it, and nothing was sent upstream. Everything was run on one Linux x86-64 machine (4 cores, 15 GB) with
clang 18 and the built-in LLVM 20.

## The last independent check

The passkey session, on b15c6dbe: nothing found against it (`reports/crypto/passkey-scrub.md`, "Fourth check"). The mask leak is
closed, 18 of 18 looks at passkey find nothing, and the 33-mark copy matches Rust with 0 mismatches in 2,862,409 comparisons for each
of two seeds, on both back ends.

## The compiler's own tests

All 1,132 test files under `compiler/` at b15c6dbe, run by the stock 0.0.22 compiler, then every file with a failure again on `dev` 589866c:

| | |
|---|---|
| Picked | 17,454 |
| Passed | 16,815 |
| Failed | 638, and 1 refused |
| Same test fails on `dev` with the same message (numbers and paths aside) | 620, and the 1 refused |
| Failed only on `vulti/all` | 18: 12 were timeouts and pass on their own; **6 are the fork's** |

**The six are not fixed**: a fix makes a new tip, and b15c6dbe is the one that was checked. In all six the fork changed something and a
test still expects the old value. Each passes on `dev`:

| Test (all in `compiler/`) | Says | Why | Branch |
|---|---|---|---|
| `codegen/hot_sizes_tests`, IR types | `704 > 680` | a function's record grew by the `@constant_time` field; the limit guards the compiler's speed | secret-lint |
| the same, query types | `656 > 632` | the same field | secret-lint |
| `llvm/llvm_unit_tests`, "typed runtime declarations" | `100 != 102` | the two trap-wipe functions are not in the table of runtime declarations; only the runtime itself calls them | trap-wipe |
| `drive_core/toolchain/elf_archive_tests` | expected linker arguments differ | the two flags against mask branches are new there | no-mask-branches |
| `link/function_tests`, "BufDropFrom" | `32 != 31` | the format version went up; with 31 put back it passes | scrub |
| `cfg/emit_bir_tests`, "46-block loop graph" | a digest differs | one new byte, the `@scrub` flag: without that byte the old digest comes back | scrub |

They should have been caught on their branches: only the tests near each change were run there.

**What this run cannot tell:** 390 of the shared failures stop where the test looks for clang 23, which is not on this machine, and
127 more are tests that name clang 23. They judge the emitted LLVM code and say nothing here for or against the fork. Run the suite
again on a machine with clang 23 before relying on it. Each file ran once.

## What each branch fixes, and what it does not

| Branch | Fixes | Does not |
|---|---|---|
| `vulti/secret-lint` 3c91235 | `@constant_time`: refuses branches and indexes on secrets in marked functions. 14 of 14 removed `declassify`s and 15 of 15 planted leaks refused; 8 false alarms in ML-DSA and ML-KEM | 1 of 27 roundabout leaks got through. It reads the source, so it cannot see a branch that LLVM adds |
| `vulti/emit-ir` 617b7cd | `--emit-ir` writes a release's optimised code, for reading | A default Linux build does not match its listing (0 of 26 objects); with `BLOOD_RELEASE_CC=clang` it does (26 of 26) |
| `vulti/trap-wipe` d1c3939 | a trap wipes every `Secret`, and arrays the program registers | `Secret<Vec<u8>>`'s heap data, registers, other threads, crash signals |
| `vulti/scrub` 7586d8d | `@scrub`: wipes a function's frame and registers when it returns. seal, passkey, vault3's deep key and cosign's operations: nothing found afterwards | see "Limits of `@scrub`" |
| `vulti/staticlib` a2ac332 | a static library for other targets from Linux; ML-KEM archives identical to LLVM's own archiver | Android packages, running on Windows, Intel Mac |
| `vulti/keep-wipes` 65ed2f1 | LLVM no longer deletes the call to a helper that only wipes its own memory | |
| `vulti/no-mask-branches` 5b38d33 | the two LLVM steps that turned masks into branches are off, for LTO too | no guarantee for a future LLVM: count the jumps again after a change |
| `vulti/inline-copies` f4f337b | small `@inline` helpers are inlined across units again (passkey JSON 865 to 717 ns; stock 731) | |
| only on `vulti/all` | an ELF static library build names unmarked functions that `@scrub` code still calls; `BLOOD_RELEASE_CC=libllvm` works for a shared library | the warning is never silent, some 29 names on a complete copy |

Each branch's tests and counts are in its own report. No branch holds a handoff or `wip-` file.

## Limits of `@scrub`

- **Marks are the user's job.** Every function that holds the secret needs one, the export included: seal's `vs_reshare_part`
  without a mark left `k_me` whole although everything below it was marked.
- **Not cleared:** what a trap leaves (it does not return), the heap, unmarked functions that were not inlined, the returned
  value, arguments passed on the stack.
- **`--opt 0`, `s` and `z` are not supported** with marks: a secret was left at each of them.
- **Link with `-z now`**: otherwise the dynamic linker saves registers on the stack at the first call of a libc function.
- **arm64 was never run**, nor macOS, iOS or Windows. AVX-512 builds (`x86-64-v4`): only the emitted text is tested.
- "Nothing found" means no copy of the forms looked for, for the inputs tried.

## Cost of the marks

Passkey with 62 marks, against the same code without. The Rust column is the passkey session's
measurement, 62 marks / 33 marks / stock; my times are the other two columns.

| | No marks | Marks | Of Rust |
|---|---|---|---|
| JSON, static library | 717 ns | 860 ns (median of 16 link orders) | 1.02 / 0.87 / 0.88 |
| `folds`, static | 60.9 us | 63.6 us (same) | 1.08 / 0.96 / 0.99 |
| JSON, shared library | 721 ns | 871 ns | 1.02 / 0.93 / 0.89, on 6a1067b6 |
| `folds`, shared | 64.2 us | 72.5 us | 1.07 / 0.99 / 0.98, on 6a1067b6 |
| calls over 30 us in seal and cosign | | 1 to 4% more (at fceb58a6) | |
| seal's `sum`, 0.36 us | | 74% more (at fceb58a6) | |

- Why the marks cost more in a shared library is only partly explained: the order of functions moves the same code by 3% either way.
- **Use the 33 marks for passkey**: they leave nothing either, and stay under Rust's time. With 62 both rows are over.
- Do not take marks off by eye: seal's `random_scalar` without its mark leaves a whole coefficient after `deal` and
  `reshare_part` (the passkey session, correcting its own advice). With it that call takes about 1.6 of Rust's time, tens of
  nanoseconds; accepted.

## How to build it

Needs Blood 0.0.22 as `blood` on the `PATH`, and about 6 GB of free memory; one build at a time.

```sh
git checkout vulti/all
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_CACHE_DIR=$OUT/cache     # its own cache, not the stock compiler's
blood build --dev blood.drive.main -o $OUT/blood-dev         # 3 to 7 min
$OUT/blood-dev build --std-store $OUT/std-store              # its own std: the stock one does not fit
export BLOOD_STD_STORE=$OUT/std-store
$OUT/blood-dev build . --release --emit staticlib -o lib.a   # in a port's folder
```

## Left for later

- The six stale tests above. The two size limits need a decision: raise them, or make the field smaller.
- A mark for "gets no secret", so that a complete copy builds without a warning. The owner decided not to build it (decision 16). Until
  then compare the warning with the last build's.
- clang 23, which the compiler's own tests want; arm64, macOS, iOS, Windows.
- The reason marks cost more in a shared library.
- `@scrub` on shares, sharing, actlog, FROST `commit`: never tried.
- Wiping the source of a move by itself; `volatile_zero` on structs of named fields; `@scrub` inside std (needs a new seed compiler).
- The forgotten-mark warning for programs, shared libraries, Apple and Windows.
- A message that says which back end made a release.
- From the sjson session, not checked by me: std has no way to make a `str` from bytes known to be UTF-8, and
  `std.bytes.is_valid_utf8_range` lacks the quick path for ASCII.
- Eight issue drafts for upstream in `upstream-issues.md`. Not posted.

## Reports

`secret-lint.md`, `emit-ir.md` and `read-optimized-code.md`, `trap-wipe.md`, `scrub.md` (+ `scrub-demo/`), `staticlib.md`, `dropped-wipe.md`,
`mask-branches.md`, `inline-always.md`, `emit-kinds.md` (which back end makes what; every finding on both kinds of library).
