# Part D, 3/3: a third of the compiler's own suite, on its own machine

**Done, 2026-12-27. 398 files: 396 pass, 2 have no test for this machine (`asm/x64_tests`, `dev_arm64/verify_tests`). OURS: 0. Fails on plain 0.0.25 too: 0. Nothing UNTESTED, no timeout, no lack of memory.**

In the main run 391 files passed whole (`suite-3.txt`). 19 tests in the 5 others failed, the same on the fork and on plain, each because of how or where they ran. Run again, whole files, on both sides, each side with a new cache folder, all pass on both:

| Tests | Cause | Pass that settled it |
|---|---|---|
| 9 in `cfg/emit_bir`, `cfg/staged_temp_borrow`, `llvm/llvm_fn_emit`, `llvm/llvm_values` | no libclang-rt-23-dev | `again-sanitizer.txt`: 9 files, all pass |
| 8 of the 10 in `drive/test_run/verdicts` | `BLOOD_NO_VERDICT_CACHE=1` inherited | `again-cache.txt`: 14 files |
| the other 2 there (lines 2470, 2898) | run as root: they set a folder to 0555 and expect writes to fail | `again-noroot.txt`: 41 of 41, under `setpriv --bounding-set -dac_override,-dac_read_search` |

So `upstream.txt`, `sanitizer.txt` and `summary.txt`, which sort the main run alone, are out of date for these 19. libclang-rt-23-dev 23.1.8 went in after the last file of the first two passes and moved libc from 2.39-0ubuntu8.13 to 8.14; only the sanitizer pass and the last one ran on 8.14.
Not judged here: the tests in `../res-D/silent.txt`, which may pass without clang 23 having judged anything; Part D traces those.

The 398 files of `../res-D/files-3.txt`, run by `run.sh` (`suite.sh 3/3`, but plain 0.0.25 at once after a failure on the fork), sorted by `../res-D/sort.py`. The test-verdict cache is off, one file at a time, clang-23 and lld-23 23.1.8 from apt.llvm.org, libc 2.39-0ubuntu8.13. The lists are named as in `../res-D/README.md`.
The tests are built by upstream's 0.0.23 (`seed/blood`), as `suite.sh` does.

## The compilers' sums depend on the linker

Blood links with lld 23 once it is installed. The same sources and the same seed, built twice here:

| `.comment` | fork | plain 0.0.25 |
|---|---|---|
| `Ubuntu LLD 23.1.8` (first, lld-23 put in while `setup.sh` ran: a mistake) | `1b2eafdb69a2595d` | `feac9a55c042c375` |
| `Ubuntu LLD 18.1.3` (second, empty caches, no lld-23) | `901550667b71c4a2` | `3d242be42edcacc4` |

The second are the expected ones. So run `setup.sh` for both **before** installing clang-23 and lld-23. No test ran before the second build.

## Tests of the verdict cache itself

The run sets `BLOOD_NO_VERDICT_CACHE=1`, and the tests inherit it. Ten tests of `compiler/drive/test_run/verdicts_tests.blood` need that cache to work (line 68: `3 != 0`, a second run that should replay), and fail on both sides. `upstream.txt` lists them, but they say nothing yet of plain 0.0.25: **UNTESTED** until they run again on both sides without the variable, each with a new empty cache folder. That is after the last file.

`run.sh` read its list on descriptor 3, which the tests inherited for the first 143 files (11:48 UTC; closed since). `std_tests/sys_process_tests`, which looks at open descriptors, comes later. A file that failed on both sides before that runs again at the end too.

## A missing sanitizer runtime that the sorter does not see

Two tests of `compiler/llvm/llvm_values_tests.blood` (lines 201 and 252) link with `-fsanitize=address` through `wn_build_run`, which returns false without the linker's message. They fail on both sides and stand in `upstream.txt`, but are most likely the missing libclang-rt-23-dev: **UNTESTED** until it is in. Then all seven files here that name `-fsanitize` run again on both sides, those that passed too: `cfg/emit_bir`, `cfg/staged_temp_borrow`, `drive_core/toolchain/sanitizer_link`, `emit/backing_obj`, `emit/link_proof`, `llvm/llvm_fn_emit`, `llvm/llvm_values`.
