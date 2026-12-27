# Part D, 3/3: a third of the compiler's own suite, on its own machine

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
