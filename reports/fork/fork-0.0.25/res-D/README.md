# Part D: the compiler's own suite on the fork, 1/3 and 2/3: done

Linux x86-64, as root, 2026-12-27. Fork `f81cf33e` (compiler SHA-256 `901550667b71c4a2`), plain 0.0.25 `427981f4` (`3d242be42edcacc4`). The last third is in `res-D3/`.
**No test fails on the fork alone.**

| 796 files, tests built by the 0.0.23 seed | |
|---|---|
| pass whole | 777 (11,863 tests pass, counting those in the files below) |
| fail, the same tests on plain 0.0.25 | 9 files, 12 tests (`rerun/upstream.txt`) |
| one test refused by the seed's runner, on both sides | 1 file (`query/stage_inst`); passes whole when our compiler builds it |
| hold no test (helpers) | 9 |
| out of memory, timeout | 0 |

`final.txt` has the line that counts for each file, with `R` where it is a rerun.

| Tests compiled BY the fork's own compiler | files | fail |
|---|---|---|
| dev: std/, compiler/std_tests, view_abi, ar_write, our commits' end-to-end tests | 374, one of them without tests | 0; 5,958 tests pass |
| `--release`: std/crypto, std/rt, std/simd | 53 | 0; 982 tests pass |
| the 10 files that do not pass above | 10 | 8, with 9 tests, each on plain 0.0.25 by its own compiler too; `view_abi` and `stage_inst` pass whole |

- **Reruns** (`rerun/`, 46 files, both sides, results cache on, a new cache folder per side): the files that name a sanitizer, those that test the results cache, and every file that had failed. The lists beside this file are the first pass and are superseded for those 46.
- **clang 23**: 23.1.8 from apt.llvm.org since file 110; files before it that need it ran again. `silent-trace.tsv`: each of the 47 tests that could have skipped the judge quietly was traced; in all 47 the test itself ran clang 23 on code at least once, and passed.
- **libc** (`libc.txt`): the main run, `lang-dev` and `lang-release` ran under 2.39-0ubuntu8.13; `rerun`, `lang-extra` and the trace under 8.14, which came with libclang-rt-23-dev.
- The causes of the 12 failures were not looked into. Several are about file permissions, which root passes by; that is a guess.
- Not covered: arm64 and macOS as hosts; Release for anything but the 53 files.

`sort.py $R/res <folder> [run]` makes the lists. `silent.txt`: the 47 tests, by reading. `files-3.txt`: the other machine's third.
