# Compiler fork: cloud session status (2026-12-25)

Machine: Linux x86-64, 4 cores, 15 GB. Seed: Blood 0.0.22. Every number here was run in this
session unless it says otherwise. Nothing here ships, and no cryptographer has reviewed it.

## State

| Branch (`vultisig/blood`) | Builds? | Tests run / passed | Demonstrated on | Not done |
|---|---|---|---|---|
| `vulti/secret-lint` | yes | its own file 32 / 32 (first run ever: 19 / 32); attribute resolve, codec and print 3 / 3; neighbouring suites pass; full compiler suite not run | ML-DSA and ML-KEM: 15 places flagged, 7 real (all already known and accepted by the standard), 8 false alarms, no new leak. 14 of 14 removed `declassify`s and 15 of 15 planted leaks refused; 26 of 27 roundabout leaks refused | full suite; machine code is not checked, by design |
| `vulti/emit-ir` | in progress | | | |
| `vulti/trap-wipe` | in progress | | | |
| `vulti/scrub` | in progress | | | |
| `vulti/staticlib` | not started (notes only, no code) | | | |

## Notes on the machine

- Two compiler builds at once run out of memory here (a build passes 5 GB resident). They are
  serialised with a lock.
- No Mac: nothing in this session checks macOS, iOS or watchOS output.
