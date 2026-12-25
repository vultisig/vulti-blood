# Compiler fork: cloud session status (2026-12-25)

Machine: Linux x86-64, 4 cores, 15 GB. Seed: Blood 0.0.22. Every number here was run in this
session unless it says otherwise. Nothing here ships, and no cryptographer has reviewed it.

## State

| Branch (`vultisig/blood`) | Builds? | Tests run / passed | Demonstrated on | Not done |
|---|---|---|---|---|
| `vulti/secret-lint` | yes | its own file 32 / 32 (first run ever: 19 / 32); attribute resolve, codec and print 3 / 3; neighbouring suites pass; full compiler suite not run | ML-DSA and ML-KEM: 15 places flagged, 7 real (all already known and accepted by the standard), 8 false alarms, no new leak. 14 of 14 removed `declassify`s and 15 of 15 planted leaks refused; 26 of 27 roundabout leaks refused | full suite; machine code is not checked, by design |
| `vulti/emit-ir` | yes | final counts to come | **Usable now**, see `read-optimized-code.md`. ML-KEM on Linux x64: the archive's 26 distinct objects are the ones the listing names | final report |
| `vulti/trap-wipe` | in progress | | | |
| `vulti/scrub` | in progress | | | |
| `vulti/staticlib` | yes | new tests 11 / 11, neighbours 23 / 23 | ML-KEM: Linux x64 and arm64 and Windows x64 and arm64 archives identical to LLVM's archivers; Linux x64 against Rust: 1,856,000 comparisons, 0 mismatches | Android package build (no NDK here), running on Windows, Intel Mac (its objects do not assemble), lint |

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
