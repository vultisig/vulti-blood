# Part D: the compiler's own suite on the fork, run in progress

`sort.py $R/res` sorts what `suite.sh` wrote, test by test. Fork compiler SHA-256 `901550667b71c4a2`, plain 0.0.25 `3d242be42edcacc4`.

- `summary.txt`: the counts. `ours.txt`: fails on the fork only. `upstream.txt`: fails on plain 0.0.25 too. `pending.txt`: plain not run yet.
- `clang23.txt`: UNTESTED for lack of clang 23, which the suite needs on Linux to judge generated code. clang-23 and lld-23 (23.1.8, apt.llvm.org) are in since file 110; the files before it that need them ran again. No libclang-rt-23-dev.
- `silent.txt`: tests that call that judge with no assert that it was found. Some skip it quietly, so a pass without clang 23 proves nothing about generated code.
- `sanitizer.txt`: UNTESTED until libclang-rt-23-dev is in. It goes in after the last file, since it updates libc (now 2.39-0ubuntu8.13) too; then these run again on both sides.
- `notest.txt`: no test for this machine. `other.txt`: no verdict (timeout, memory, refused, not compiled).
- `lang-dev/`, `lang-release/`: tests compiled BY the compiler under test (the fork's, then plain 0.0.25's for a file that fails), not by the seed.
- `files-3.txt`: the third that another machine runs; its results are in `res-D3/`.
