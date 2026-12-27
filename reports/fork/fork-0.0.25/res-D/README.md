# Part D: the compiler's own suite on the fork, run in progress

`sort.py $R/res` sorts what `suite.sh` wrote, test by test. Fork compiler SHA-256 `901550667b71c4a2`, plain 0.0.25 `3d242be42edcacc4`.

- `summary.txt`: the counts. `ours.txt`: fails on the fork only. `upstream.txt`: fails on plain 0.0.25 too. `pending.txt`: plain not run yet.
- `clang23.txt`: UNTESTED. On Linux the suite's judge of generated code needs clang 23; this machine has 18.
- `silent.txt`: tests that call that judge with no assert that it was found. Some skip it quietly, so a pass here proves nothing about generated code.
- `notest.txt`: no test for this machine. `other.txt`: no verdict (timeout, memory, refused, not compiled).
