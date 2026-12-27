# Fuzzing what comes from outside

Which entry points there are and who can reach them: `reports/fuzz/surfaces.md`. What ran and what it found: `reports/fuzz/status.md`. Linux x86-64, clang 18 with its runtimes (Ubuntu's
`clang-18` and `libclang-rt-18-dev`), Rust, Python 3, Blood 0.0.22 for `core` and 0.0.23 for `net`.

Coverage: Blood compiles through the clang that `BLOOD_CC` names, and `fzclang` is one that adds `-fsanitize=fuzzer-no-link`. No change to Blood. `--asan` adds Blood's own.

| Program | What it holds | What stops it |
|---|---|---|
| `core` (`build.sh`) | the Mac app's library and the real vulti-ffi `3f6bfc16`, both with coverage (the Rust in its core and JSON reader, `rustc-cov`) | another answer, length or number of random bytes than the Rust's; a trap; a panic in the Rust; a hang; a memory fault |
| `net` (`net/build.sh`) | the packages of `blood/net`, driven by `net/net_fuzz.blood`: steps of messages, some sealed with the harness's keys, so that they are read past the first check | a trap; a promise that does not hold (what is read, written and read again is the same; bounds; no path to a wrong certificate); a hang; a memory fault. **No original beside it** |

`core` takes the case helpers of `mac/differential` as they are (`core/build.rs`): each calls the Rust and says what Blood must answer.

```sh
checks/fuzz/build.sh; checks/fuzz/net/build.sh
target/mac-cases/release/vb-mac-cases 3 1 codes > RAW/codes      # and the other parts: mac/differential
checks/fuzz/seeds.py RAW WORK/corpus; checks/fuzz/net/seeds.py WORK/corpus
FZ=record FZ_SEEDS=WORK/corpus/record:200 target/fuzz/core       # for record, package, backup, handshake, dealing, sync as well
checks/fuzz/run.sh WORK -j 4 -s 300                              # without an end; -b target/fuzz/net for the other
checks/fuzz/tally.py WORK
FZ=sync target/fuzz/core WORK/found/sync/crash-...               # one input again
checks/fuzz/broken.sh WORK/seeds 45                              # planted faults, broken.txt
```

A finding goes to the coordinating session by message with its smallest input (`-minimize_crash=1`), and becomes a test here only once it is known to be Blood's alone.
