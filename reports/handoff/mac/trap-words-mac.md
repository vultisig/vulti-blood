# The trap-words test on the Mac (queue entry 99)

2026-12-27, 22:42 to 22:45 +04, macOS (Darwin 25.6.0), Apple Swift 6.4.2, kotlinc 2.4.21. Source `dd023d1d` (`vulti-wip/trap-words`), a scratch clone, nothing in it mended.

## Outcome

- **The Swift compiles**, with warnings as errors: `bindgen/runtime/VBRuntime.swift` and `bindgen/tests/swift/main.swift`.
- **`trapWords` fails nothing** in the three Swift runs.
- **`bindgen/run-tests.sh` ran whole, exit 0**, the Kotlin parts too (kotlinc, a JDK and JNA 5.17.0 are on this Mac).
- **The test does catch the old fault:** with the parent commit's `VBRuntime.swift` in a copy, 11 of its 12 checks fail. The one that passes is one of the texts looked at, not looked into further.

## Counts

| Run | Libraries | Checks | Failed |
|---|---|--:|--:|
| Swift, linked statically | Blood | 7,006 | 0 |
| Swift, dynamic | Blood | 7,006 | 0 |
| Swift, dynamic | Rust reference | 7,005 | 0 |
| Kotlin over JNA | Blood | 7,006 | 0 |
| Kotlin over JNA | Rust reference | 7,005 | 0 |
| Kotlin over JNI | Blood | 7,006 | 0 |
| Control: Swift, dynamic, old `VBRuntime.swift` | Blood | 7,006 | 11 (wanted) |

The script prints no line of its own for `trapWords`; its checks are in the totals, and a failed one prints `FAIL`. There is none.
All four Rust references were built (no `NOTE` line), so "Rust reference" is the Rust.

## Which compiler each step used

- Dynamic libraries (`scripts/build-blood.sh`): the fork, `0.0.23 (#a6b7e1c4)`, by `PATH` and `VB_BLOOD=0.0.23`.
- Static libraries: the fork too. The script puts `$HOME/.blood/bin` first in `PATH`, so `HOME` was a scratch folder whose `.blood/bin/blood` is a link to the fork.
  **The installed 0.0.22 was not used, so the script as pinned (0.0.22 throughout) is not what was tested.**

## What stopped the two earlier tries

1. `BLOOD_VERSION` pins 0.0.22: `VB_BLOOD=0.0.23` is needed with the fork (`earlier-1.log`).
2. No std store for the fork: every std name was unbound (`earlier-2.log`). `BLOOD_STD_STORE` now names a copy of entry 27's store, built for this same compiler.

## Commands

`env.sh` in the folder beside this file has every setting. `E` = `SCRATCH/mac3/e99`.

```sh
. $E/env.sh; cd $E/vb && nice -n 19 sh -x bindgen/run-tests.sh
nice -n 19 swiftc -typecheck bindgen/runtime/VBRuntime.swift       # exit 0, no output
```

The control: `git show HEAD~1:bindgen/runtime/VBRuntime.swift` over a copy of the generated Swift, then the script's own `swiftc` line (`control.log`).
Jobs were held to 4 by `BLOOD_JOBS` and its like and `CARGO_BUILD_JOBS`; `swiftc` and `kotlinc` have no limit set by the script.

## Not run

- Android: `ANDROID_NDK_HOME` was unset, so the script skips it.
- `run-tests.sh bench`: not asked for.
- `mac/swift/DropIn/vulti_ffi.swift`, which the commit changes too: not compiled.

## Logs (`trap-words-mac/`)

`run-tests.out`, `run-tests.err` (with `sh -x`), `typecheck.log`, `control.log`, `tools.log`, `env.sh`, `earlier-1.log`, `earlier-2.log`.
