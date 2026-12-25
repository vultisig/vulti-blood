# Compiler fork: cloud session status (2026-12-25)

Machine: Linux x86-64, 4 cores, 15 GB. Seed: Blood 0.0.22. Every number here was run in this
session unless it says otherwise. Nothing here ships, and no cryptographer has reviewed it.

## State

| Branch (`vultisig/blood`) | Builds? | Tests run / passed | Demonstrated on | Not done |
|---|---|---|---|---|
| `vulti/secret-lint` | building | the pass's own file 32 / 32 (first run ever was 19 / 32); attribute resolve, codec and print tests written and passing | not yet | demo on ML-DSA and ML-KEM, lint, docs |
| `vulti/emit-ir` | in progress | | | |
| `vulti/trap-wipe` | in progress | | | |
| `vulti/scrub` | not started | | | |
| `vulti/staticlib` | not started (notes only, no code) | | | |

## Notes on the machine

- Two compiler builds at once run out of memory here (a build passes 5 GB resident). They are
  serialised with a lock.
- No Mac: nothing in this session checks macOS, iOS or watchOS output.
