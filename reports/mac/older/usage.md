# usage at 3f6bfc16

Old pin `f4d743b`. `git diff f4d743b 3f6bfc16 -- crates/vulti-core/src/usage.rs` is empty: only the pin moves. The port is unchanged, and so is its library (clang, the same sha256
before and after).

## Mismatches before

None: the old port is the port.

## Changed

- `harness/usage/broken.txt`, new: 18 broken copies. `scripts/broken.py` looks for `harness-usage`, so it was run from a scratch copy with links, and with `VB_BLOOD_LIB` set.
- `harness/usage/src/gen.rs`: 9 fixed cases of an id written twice in a record. The broken copy that keeps the first of the two passed without them. Not a fault of the port.
- `vectors/usage.jsonl`: 619 to 628. None of the old ones changed.
- `blood/usage/HARDENING.md`: the pin.

## Runs

| | |
|---|---|
| `blood check`, `blood test` | clean; 15 of 15 |
| Harness tests, both back ends | 14 of 14 in 4 programs, each back end |
| Differential, seeds 1 and 7741, both back ends, default | 5,015 cases a run, 0 mismatches |
| The same, 40,000 cases | 40,015 cases a run, 0 mismatches |
| Broken copies | 18 of 18 |
| `vbgen check` | the same 3 functions |

Libraries, sha256: clang `ab7d9ada842dec66…`, Blood's own `0aa41eeb133e1d03…`.

**This harness reads `VB_BLOOD_LIB`, not `VB_BLOOD_LIB_USAGE`.** With the second name it quietly tests `target/blood/libvb_usage.so`. The first round here did so; the broken copies
showed it (0 of 18), and every run above was made again with the right name.

## Not checked

macOS and arm64. Speed.

OWNER: nothing.

## Run again by the lead

Seed 78, on both back ends, every test of the harness: 0 mismatches, 0 traps.

## Wipes

`usage.rs` has none: no `Zeroize`, `Zeroizing`, `Drop` or `zeroize`. It holds days, counts and ids. The port has none either. Nothing changed, nothing run; the module has no wipe test.
