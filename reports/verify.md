# Independent verification of the Blood ports

2026-12-24. Everything below was run by an agent that wrote none of the ports.
Repo at `d20492b` when it began (18:15), `cfac68c` when it ended; the commits
between touch none of the fourteen modules here. `picture_key` and
`picture_gallery` are left out. `blood 0.0.22 (#609f4152, store vintage
#97d9c993)`, as pinned. Apple M5 Max, 18 cores.

How it was run:

- In the repo, not in a copy: the workspace loaded with `--locked --offline`.
  Cargo built into `target/verify` (new) and every Blood library was removed
  and rebuilt. Two things used a copy of the repo in the scratchpad: the
  list_model app runners built from nothing, and the corrected harness-kit test.
- The rebuilt library was byte for byte the one that was there, for all 14.
- `blood test` in the repo answers some tests from a cache (`cached=N`; for
  behind, all 16). It was run again in a copy without `.blood/` and with
  `BLOOD_NO_VERDICT_CACHE=1`: every test executed and passed.
- Mutations and libraries with a wipe removed were built from copies and
  loaded with `VB_BLOOD_LIB_<M>` (`VB_BLOOD_LIB` for usage).
- `VB_REQUIRE_BLOOD=1` turns a missing library into a panic in every harness
  (read in harness-kit `Lib::load_or_skip`, harness/src/blood.rs and the
  test files). No test printed SKIPPED.
- **A trap in the instructions for step 8.** One `CARGO_TARGET_DIR` shared by
  several worktrees gives wrong results: every vulti-core branch then ran a
  binary with the same 107 tests, and the branches' own integration tests
  failed to build or failed. Apparently cargo took a build of another worktree
  as current. With a directory each, the totals differ and everything passes. Those runs were thrown away. The lines below are from one target
  directory per branch (`target/verify-vulti/<module>`). Anyone who checks two
  worktrees with one target directory gets this.


## usage

Checks, in the repo, then the fresh library (`before` is the file that was there, `after` the rebuilt one):

```
blood check | rc=0 | 0s | ok: check
blood lint | rc=0 | 0s | ok: 0 lint findings
blood test | rc=0 | 1s | ok listed=0 picked=15 executed=11 passed=15 failed=0 skipped=0 refused=0 cached=4
blood test --release | rc=0 | 0s | ok listed=0 picked=15 executed=15 passed=15 failed=0 skipped=0 refused=0
before target/blood/libvb_usage.dylib 416110 82c145bd56377301
before target/blood/vb_usage.h 1995 ba64cf377656a14c
build rc=0
after  target/blood/libvb_usage.dylib 416110 82c145bd56377301
after  target/blood/vb_usage.h 1995 ba64cf377656a14c
```

`blood test` again in a copy with no `.blood/` store and `BLOOD_NO_VERDICT_CACHE=1`: `ok listed=0 picked=15 executed=15 passed=15 failed=0 skipped=0 refused=0`

Harness (`VB_REQUIRE_BLOOD=1 cargo test --release -- --nocapture`):

```
test old_and_new_devices_agree_on_full_records ... ok
test result: ok. 3 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.60s
Blood library against the Rust reference, 15 large and 5000 random cases, seed 1 (4270 with a result):
  add: 1669 cases, 0 mismatches
  entry: 1684 cases, 0 mismatches
  summary: 1662 cases, 0 mismatches
test blood_agrees_with_the_reference_on_random_cases ... ok
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.36s
test add_agrees ... ok
test entry_and_summary_agree ... ok
test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.02s
Blood library /Users/dev/Dev/Vulti/vulti-blood/harness/../target/blood/libvb_usage.dylib against vectors/usage.jsonl (traps are checked after every call):
  add: 324 cases, 0 mismatches
  entry: 162 cases, 0 mismatches
  summary: 133 cases, 0 mismatches
test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.04s
```

Vectors:

```
vectors rc=0
vectors: identical bytes
git: []
-rw-r--r--@ 1 dev  staff  4738922 Dec 24 18:17 vectors/usage.jsonl
```

Larger differential:

```
diff usage n=50000 seed=24681357
rc=0 2s
the Rust reference: 15 large and 50000 random cases, seed 24681357, no panic (42337 with a result)
Blood library against the Rust reference, 15 large and 50000 random cases, seed 24681357 (42337 with a result):
  add: 16770 cases, 0 mismatches
  entry: 16551 cases, 0 mismatches
  summary: 16694 cases, 0 mismatches
test blood_agrees_with_the_reference_on_random_cases ... ok
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.30s
```

Mutation (see the note below for the change):

```
rc=101
test blood_agrees_with_the_reference_on_random_cases ... FAILED
test result: FAILED. 0 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.15s
test blood_reproduces_the_vectors ... FAILED
test result: FAILED. 4 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.04s
  entry: 162 cases, 41 mismatches
  entry: 1684 cases, 62 mismatches
```

Vulti branch:

```
pin f4d743baa0a32152b3b5b44be741cd1b16d13138 tip f4d743baa0a32152b3b5b44be741cd1b16d13138 SAME
worktree HEAD f4d743baa0a32152b3b5b44be741cd1b16d13138 before:[]
--lib usage: rc=0
test result: ok. 15 passed; 0 failed; 0 ignored; 0 measured; 92 filtered out; finished in 0.03s
after:[]
```

Timings, three runs:

```
usage (waited 120s)
-- run 1 | 19:04  up 12:31, 1 user, load averages: 7.99 11.95 14.53
usage seam, macos aarch64, release build, median and fastest of 41 runs after 5 warm-up
| Operation | Input | Output | Implementation | Median | Fastest | Blood / Rust |
|---|---:|---:|---|---:|---:|---:|
| `add`: parse a full record (2,000 entries, 20,000 cells), add 200 uses, write it | 229631 B | 224027 B | Rust, direct | 2.564 ms | 2.485 ms | |
| `add`: parse a full record (2,000 entries, 20,000 cells), add 200 uses, write it | 229631 B | 224027 B | Rust, C seam | 2.556 ms | 2.491 ms | |
| `add`: parse a full record (2,000 entries, 20,000 cells), add 200 uses, write it | 229631 B | 224027 B | Blood, C seam | 1.043 ms | 0.999 ms | 0.41x |
| `summary`: 3 full records | 672100 B | 64013 B | Rust, direct | 3.919 ms | 3.870 ms | |
| `summary`: 3 full records | 672100 B | 64013 B | Rust, C seam | 3.952 ms | 3.863 ms | |
| `summary`: 3 full records | 672100 B | 64013 B | Blood, C seam | 1.599 ms | 1.559 ms | 0.40x |
| `entry`: one entry in 3 full records | 672116 B | 87 B | Rust, direct | 3.043 ms | 2.975 ms | |
| `entry`: one entry in 3 full records | 672116 B | 87 B | Rust, C seam | 3.009 ms | 2.966 ms | |
| `entry`: one entry in 3 full records | 672116 B | 87 B | Blood, C seam | 1.074 ms | 1.058 ms | 0.36x |
Blood / Rust: the Blood library's median over "Rust, C seam"'s, the same calls through the same C symbols. Under 1 is faster.
-- run 2 | 19:04  up 12:31, 1 user, load averages: 7.99 11.95 14.53
usage seam, macos aarch64, release build, median and fastest of 41 runs after 5 warm-up
| Operation | Input | Output | Implementation | Median | Fastest | Blood / Rust |
|---|---:|---:|---|---:|---:|---:|
| `add`: parse a full record (2,000 entries, 20,000 cells), add 200 uses, write it | 229631 B | 224027 B | Rust, direct | 2.501 ms | 2.414 ms | |
| `add`: parse a full record (2,000 entries, 20,000 cells), add 200 uses, write it | 229631 B | 224027 B | Rust, C seam | 2.742 ms | 2.727 ms | |
| `add`: parse a full record (2,000 entries, 20,000 cells), add 200 uses, write it | 229631 B | 224027 B | Blood, C seam | 1.019 ms | 0.989 ms | 0.37x |
| `summary`: 3 full records | 672100 B | 64013 B | Rust, direct | 4.007 ms | 3.826 ms | |
| `summary`: 3 full records | 672100 B | 64013 B | Rust, C seam | 4.005 ms | 3.930 ms | |
| `summary`: 3 full records | 672100 B | 64013 B | Blood, C seam | 1.655 ms | 1.627 ms | 0.41x |
| `entry`: one entry in 3 full records | 672116 B | 87 B | Rust, direct | 3.085 ms | 3.005 ms | |
| `entry`: one entry in 3 full records | 672116 B | 87 B | Rust, C seam | 3.096 ms | 3.021 ms | |
| `entry`: one entry in 3 full records | 672116 B | 87 B | Blood, C seam | 1.084 ms | 1.063 ms | 0.35x |
Blood / Rust: the Blood library's median over "Rust, C seam"'s, the same calls through the same C symbols. Under 1 is faster.
-- run 3 | 19:04  up 12:31, 1 user, load averages: 7.99 11.95 14.53
usage seam, macos aarch64, release build, median and fastest of 41 runs after 5 warm-up
| Operation | Input | Output | Implementation | Median | Fastest | Blood / Rust |
|---|---:|---:|---|---:|---:|---:|
| `add`: parse a full record (2,000 entries, 20,000 cells), add 200 uses, write it | 229631 B | 224027 B | Rust, direct | 2.568 ms | 2.486 ms | |
| `add`: parse a full record (2,000 entries, 20,000 cells), add 200 uses, write it | 229631 B | 224027 B | Rust, C seam | 2.732 ms | 2.618 ms | |
| `add`: parse a full record (2,000 entries, 20,000 cells), add 200 uses, write it | 229631 B | 224027 B | Blood, C seam | 1.059 ms | 1.035 ms | 0.39x |
| `summary`: 3 full records | 672100 B | 64013 B | Rust, direct | 3.927 ms | 3.873 ms | |
| `summary`: 3 full records | 672100 B | 64013 B | Rust, C seam | 4.393 ms | 3.973 ms | |
| `summary`: 3 full records | 672100 B | 64013 B | Blood, C seam | 1.909 ms | 1.579 ms | 0.43x |
| `entry`: one entry in 3 full records | 672116 B | 87 B | Rust, direct | 3.199 ms | 3.005 ms | |
| `entry`: one entry in 3 full records | 672116 B | 87 B | Rust, C seam | 3.446 ms | 3.136 ms | |
| `entry`: one entry in 3 full records | 672116 B | 87 B | Blood, C seam | 1.096 ms | 1.075 ms | 0.32x |
Blood / Rust: the Blood library's median over "Rust, C seam"'s, the same calls through the same C symbols. Under 1 is faster.
```

Notes: mutation `back >= 0` to `back > 0` (usage.blood:431). The harness is its own older copy of the kit, with the same rules.


## login_page

Checks, in the repo, then the fresh library (`before` is the file that was there, `after` the rebuilt one):

```
blood check | rc=0 | 0s | ok: check
blood lint | rc=0 | 0s | ok: 0 lint findings
blood test | rc=0 | 1s | ok listed=0 picked=20 executed=16 passed=20 failed=0 skipped=0 refused=0 cached=4
blood test --release | rc=0 | 0s | ok listed=0 picked=20 executed=20 passed=20 failed=0 skipped=0 refused=0
before target/blood/libvb_login_page.dylib 201331 d00b3ad496c74623
before target/blood/vb_login_page.h 2148 2a63faf3ccf7b962
build rc=0
after  target/blood/libvb_login_page.dylib 201331 d00b3ad496c74623
after  target/blood/vb_login_page.h 2148 2a63faf3ccf7b962
```

`blood test` again in a copy with no `.blood/` store and `BLOOD_NO_VERDICT_CACHE=1`: `ok listed=0 picked=20 executed=20 passed=20 failed=0 skipped=0 refused=0`

Harness (`VB_REQUIRE_BLOOD=1 cargo test --release -- --nocapture`):

```
test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.87s
Blood against the Rust reference, 5000 random cases, seed 1 (1640 with an address, 520 not UTF-8), 0 traps:
  normalize: 2505 cases, 0 mismatches
  of_proposal: 1260 cases, 0 mismatches
  open: 1235 cases, 0 mismatches
test blood_agrees_with_the_reference_on_random_cases ... ok
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.45s
test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
Blood against vectors/login_page.tsv, 2379 cases, 0 traps:
  normalize: 1436 cases, 0 mismatches
  of_proposal: 287 cases, 0 mismatches
  open: 656 cases, 0 mismatches
test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.02s
```

Vectors:

```
vectors rc=0
vectors: identical bytes
git: []
-rw-r--r--@ 1 dev  staff  473201 Dec 24 18:17 vectors/login_page.tsv
```

Larger differential:

```
diff login_page n=50000 seed=24681357
rc=0 0s
Blood against the Rust reference, 50000 random cases, seed 24681357 (15982 with an address, 5424 not UTF-8), 0 traps:
  normalize: 24901 cases, 0 mismatches
  of_proposal: 12578 cases, 0 mismatches
  open: 12521 cases, 0 mismatches
test blood_agrees_with_the_reference_on_random_cases ... ok
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.10s
```

Mutation (see the note below for the change):

```
rc=101
test blood_agrees_with_the_reference_on_random_cases ... FAILED
test result: FAILED. 0 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.65s
test blood_reproduces_the_vectors ... FAILED
test result: FAILED. 4 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.02s
  open: 1235 cases, 5 mismatches
  open: 656 cases, 2 mismatches
2 of 2379 cases differ:
5 of 5000 cases differ:
```

Vulti branch:

```
pin c9d8299b31a074a004b1d912b62155af2a5b3ee6 tip c9d8299b31a074a004b1d912b62155af2a5b3ee6 SAME
worktree HEAD c9d8299b31a074a004b1d912b62155af2a5b3ee6 before:[]
--lib login_page: rc=0
test result: ok. 18 passed; 0 failed; 0 ignored; 0 measured; 90 filtered out; finished in 0.15s
after:[]
```

Timings, three runs:

```
login_page (waited 0s)
-- run 1 | 19:04  up 12:31, 1 user, load averages: 7.59 11.81 14.46
login_page seam, macos aarch64, median and fastest of 41 runs after 5 warm-up
| Batch | Input | Implementation | Median | Fastest | Blood / Rust |
|---|---:|---|---:|---:|---:|
| normalize, 5,000 mixed addresses | 676754 B | Rust, direct | 1.938 ms | 1.547 ms |  |
| normalize, 5,000 mixed addresses | 676754 B | Rust, C seam | 2.062 ms | 1.683 ms |  |
| normalize, 5,000 mixed addresses | 676754 B | Blood, C seam | 1.567 ms | 1.272 ms | 0.76x |
| open, 5,000 mixed | 538928 B | Rust, direct | 2.599 ms | 2.419 ms |  |
| open, 5,000 mixed | 538928 B | Rust, C seam | 2.587 ms | 2.515 ms |  |
| open, 5,000 mixed | 538928 B | Blood, C seam | 1.701 ms | 1.655 ms | 0.66x |
| of_proposal, 5,000 mixed (Rust also does the two suffix-list lookups) | 778501 B | Rust, direct | 2.392 ms | 2.352 ms |  |
| of_proposal, 5,000 mixed (Rust also does the two suffix-list lookups) | 778501 B | Rust, C seam | 2.524 ms | 2.457 ms |  |
| of_proposal, 5,000 mixed (Rust also does the two suffix-list lookups) | 778501 B | Blood, C seam | 1.481 ms | 1.456 ms | 0.59x |
| normalize, 1,000 of a 2,048-byte address | 2059000 B | Rust, direct | 6.436 ms | 6.215 ms |  |
| normalize, 1,000 of a 2,048-byte address | 2059000 B | Rust, C seam | 6.517 ms | 6.346 ms |  |
| normalize, 1,000 of a 2,048-byte address | 2059000 B | Blood, C seam | 5.395 ms | 5.179 ms | 0.83x |
-- run 2 | 19:04  up 12:31, 1 user, load averages: 7.59 11.81 14.46
login_page seam, macos aarch64, median and fastest of 41 runs after 5 warm-up
| Batch | Input | Implementation | Median | Fastest | Blood / Rust |
|---|---:|---|---:|---:|---:|
| normalize, 5,000 mixed addresses | 676754 B | Rust, direct | 1.623 ms | 1.530 ms |  |
| normalize, 5,000 mixed addresses | 676754 B | Rust, C seam | 1.672 ms | 1.607 ms |  |
| normalize, 5,000 mixed addresses | 676754 B | Blood, C seam | 1.402 ms | 1.298 ms | 0.84x |
| open, 5,000 mixed | 538928 B | Rust, direct | 2.574 ms | 2.519 ms |  |
| open, 5,000 mixed | 538928 B | Rust, C seam | 2.772 ms | 2.682 ms |  |
| open, 5,000 mixed | 538928 B | Blood, C seam | 1.761 ms | 1.715 ms | 0.64x |
| of_proposal, 5,000 mixed (Rust also does the two suffix-list lookups) | 778501 B | Rust, direct | 2.513 ms | 2.438 ms |  |
| of_proposal, 5,000 mixed (Rust also does the two suffix-list lookups) | 778501 B | Rust, C seam | 2.650 ms | 2.551 ms |  |
| of_proposal, 5,000 mixed (Rust also does the two suffix-list lookups) | 778501 B | Blood, C seam | 1.602 ms | 1.547 ms | 0.60x |
| normalize, 1,000 of a 2,048-byte address | 2059000 B | Rust, direct | 8.088 ms | 6.526 ms |  |
| normalize, 1,000 of a 2,048-byte address | 2059000 B | Rust, C seam | 7.618 ms | 6.628 ms |  |
| normalize, 1,000 of a 2,048-byte address | 2059000 B | Blood, C seam | 5.397 ms | 5.131 ms | 0.71x |
-- run 3 | 19:04  up 12:31, 1 user, load averages: 7.54 11.73 14.42
login_page seam, macos aarch64, median and fastest of 41 runs after 5 warm-up
| Batch | Input | Implementation | Median | Fastest | Blood / Rust |
|---|---:|---|---:|---:|---:|
| normalize, 5,000 mixed addresses | 676754 B | Rust, direct | 1.533 ms | 1.515 ms |  |
| normalize, 5,000 mixed addresses | 676754 B | Rust, C seam | 1.653 ms | 1.615 ms |  |
| normalize, 5,000 mixed addresses | 676754 B | Blood, C seam | 1.260 ms | 1.234 ms | 0.76x |
| open, 5,000 mixed | 538928 B | Rust, direct | 2.419 ms | 2.353 ms |  |
| open, 5,000 mixed | 538928 B | Rust, C seam | 2.487 ms | 2.457 ms |  |
| open, 5,000 mixed | 538928 B | Blood, C seam | 1.698 ms | 1.661 ms | 0.68x |
| of_proposal, 5,000 mixed (Rust also does the two suffix-list lookups) | 778501 B | Rust, direct | 2.431 ms | 2.375 ms |  |
| of_proposal, 5,000 mixed (Rust also does the two suffix-list lookups) | 778501 B | Rust, C seam | 2.499 ms | 2.459 ms |  |
| of_proposal, 5,000 mixed (Rust also does the two suffix-list lookups) | 778501 B | Blood, C seam | 1.482 ms | 1.461 ms | 0.59x |
| normalize, 1,000 of a 2,048-byte address | 2059000 B | Rust, direct | 8.295 ms | 6.300 ms |  |
| normalize, 1,000 of a 2,048-byte address | 2059000 B | Rust, C seam | 6.670 ms | 6.370 ms |  |
| normalize, 1,000 of a 2,048-byte address | 2059000 B | Blood, C seam | 5.407 ms | 5.305 ms | 0.81x |
```

Notes: mutation `len() > 32` to `>= 32` (login_page.blood:168): 2 vectors and 5 of 5,000 random cases. No memory-wipe test of the Blood library.


## genpass

Checks, in the repo, then the fresh library (`before` is the file that was there, `after` the rebuilt one):

```
blood check | rc=0 | 0s | ok: check
blood lint | rc=0 | 0s | ok: 0 lint findings
blood test | rc=0 | 0s | ok listed=0 picked=12 executed=7 passed=12 failed=0 skipped=0 refused=0 cached=5
blood test --release | rc=0 | 1s | ok listed=0 picked=12 executed=12 passed=12 failed=0 skipped=0 refused=0
before target/blood/libvb_genpass.dylib 201552 f4ddb23e76507d76
before target/blood/vb_genpass.h 2333 bb3c8b43b80938f0
build rc=0
after  target/blood/libvb_genpass.dylib 201552 f4ddb23e76507d76
after  target/blood/vb_genpass.h 2333 bb3c8b43b80938f0
```

`blood test` again in a copy with no `.blood/` store and `BLOOD_NO_VERDICT_CACHE=1`: `ok listed=0 picked=12 executed=12 passed=12 failed=0 skipped=0 refused=0`

Harness (`VB_REQUIRE_BLOOD=1 cargo test --release -- --nocapture`):

```
Blood against the reference, seed 1: 5000 cases, 0 mismatches, 0 traps
  crack_times: 161 cases, 0 mismatches
  generate_password: 3544 cases, 0 mismatches
  human_duration: 985 cases, 0 mismatches
  password_bits: 156 cases, 0 mismatches
  strength_line: 154 cases, 0 mismatches
test blood_agrees_with_the_reference_on_random_cases ... ok
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.43s
test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.02s
test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.44s
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.32s
Blood against vectors/genpass.tsv: 2438 cases, 0 mismatches, 0 traps
  crack_times: 180 cases, 0 mismatches
  generate_password: 726 cases, 0 mismatches
  human_duration: 1172 cases, 0 mismatches
  password_bits: 180 cases, 0 mismatches
  strength_line: 180 cases, 0 mismatches
test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
```

Vectors:

```
vectors rc=0
vectors: identical bytes
git: []
-rw-r--r--@ 1 dev  staff  220214 Dec 24 18:17 vectors/genpass.tsv
```

Larger differential:

```
diff genpass n=50000 seed=24681357
rc=0 0s
Blood against the reference, seed 24681357: 50000 cases, 0 mismatches, 0 traps
  passwords: 27082 made (4487 with refused draws), 7944 with no result
  crack_times: 1663 cases, 0 mismatches
  generate_password: 35026 cases, 0 mismatches
  human_duration: 10060 cases, 0 mismatches
  password_bits: 1618 cases, 0 mismatches
  strength_line: 1633 cases, 0 mismatches
test blood_agrees_with_the_reference_on_random_cases ... ok
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.02s
```

Mutation (see the note below for the change):

```
rc=101
test blood_agrees_with_the_reference_on_random_cases ... FAILED
test result: FAILED. 0 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.64s
test blood_keeps_the_rules ... FAILED
test blood_on_many_threads ... FAILED
test blood_reproduces_the_vectors ... FAILED
test result: FAILED. 4 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.01s
  generate_password: 3544 cases, 265 mismatches
  generate_password: 726 cases, 9 mismatches
265 of 5000 cases differ:
9 of 2438 cases differ:
Blood against the reference, seed 1: 5000 cases, 265 mismatches, 0 traps
Blood against vectors/genpass.tsv: 2438 cases, 9 mismatches, 0 traps
```

Vulti branch:

```
pin 65ca4bde63a0a988f7227667aed2b6cf0ac6b8aa tip 65ca4bde63a0a988f7227667aed2b6cf0ac6b8aa SAME
worktree HEAD 65ca4bde63a0a988f7227667aed2b6cf0ac6b8aa before:[]
--lib genpass: rc=0
test result: ok. 9 passed; 0 failed; 0 ignored; 0 measured; 93 filtered out; finished in 0.00s
--test genpass_memory: rc=0
test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.01s
after:[]
```

Timings, three runs:

```
genpass (waited 0s)
-- run 1 | 19:04  up 12:31, 1 user, load averages: 7.54 11.73 14.42
genpass seam, macos aarch64, 1000 calls a run, 101 runs after 10 warm-up; times are per call
| Operation | Implementation | Median | Fastest | Blood / Rust |
|---|---|---:|---:|---:|
| generate_password, default style | Rust, C seam | 0.134 us | 0.133 us | |
| generate_password, default style | Blood, C seam | 0.088 us | 0.087 us | 0.65x |
| strength_line, default style | Rust, C seam | 0.183 us | 0.181 us | |
| strength_line, default style | Blood, C seam | 0.097 us | 0.096 us | 0.53x |
| password_bits, default style | Rust, C seam | 0.032 us | 0.032 us | |
| password_bits, default style | Blood, C seam | 0.038 us | 0.037 us | 1.17x |
| human_duration, 11,000 years | Rust, C seam | 0.110 us | 0.107 us | |
| human_duration, 11,000 years | Blood, C seam | 0.099 us | 0.094 us | 0.90x |
-- run 2 | 19:04  up 12:31, 1 user, load averages: 7.54 11.73 14.42
genpass seam, macos aarch64, 1000 calls a run, 101 runs after 10 warm-up; times are per call
| Operation | Implementation | Median | Fastest | Blood / Rust |
|---|---|---:|---:|---:|
| generate_password, default style | Rust, C seam | 0.135 us | 0.129 us | |
| generate_password, default style | Blood, C seam | 0.089 us | 0.088 us | 0.66x |
| strength_line, default style | Rust, C seam | 0.213 us | 0.186 us | |
| strength_line, default style | Blood, C seam | 0.101 us | 0.095 us | 0.47x |
| password_bits, default style | Rust, C seam | 0.033 us | 0.033 us | |
| password_bits, default style | Blood, C seam | 0.037 us | 0.037 us | 1.12x |
| human_duration, 11,000 years | Rust, C seam | 0.110 us | 0.109 us | |
| human_duration, 11,000 years | Blood, C seam | 0.091 us | 0.088 us | 0.83x |
-- run 3 | 19:04  up 12:31, 1 user, load averages: 7.54 11.73 14.42
genpass seam, macos aarch64, 1000 calls a run, 101 runs after 10 warm-up; times are per call
| Operation | Implementation | Median | Fastest | Blood / Rust |
|---|---|---:|---:|---:|
| generate_password, default style | Rust, C seam | 0.140 us | 0.134 us | |
| generate_password, default style | Blood, C seam | 0.087 us | 0.085 us | 0.62x |
| strength_line, default style | Rust, C seam | 0.182 us | 0.180 us | |
| strength_line, default style | Blood, C seam | 0.094 us | 0.092 us | 0.52x |
| password_bits, default style | Rust, C seam | 0.035 us | 0.034 us | |
| password_bits, default style | Blood, C seam | 0.037 us | 0.037 us | 1.08x |
| human_duration, 11,000 years | Rust, C seam | 0.127 us | 0.105 us | |
| human_duration, 11,000 years | Blood, C seam | 0.082 us | 0.080 us | 0.65x |
```

Notes: mutation `> MAX_WORDS` to `>=` (genpass.blood:83). The mutant also made `the_system_export_keeps_the_rules` spin for ever (`generate_password_system` tries again on `Malformed`, its own check having let the style through), so that process was killed; that is the mutant's doing, not a fault of the port. No memory-wipe test of the Blood library (the seam wipes, by reading).


## csv

Checks, in the repo, then the fresh library (`before` is the file that was there, `after` the rebuilt one):

```
blood check | rc=0 | 0s | ok: check
blood lint | rc=0 | 0s | ok: 0 lint findings
blood test | rc=0 | 1s | ok listed=0 picked=18 executed=15 passed=18 failed=0 skipped=0 refused=0 cached=3
blood test --release | rc=0 | 2s | ok listed=0 picked=18 executed=18 passed=18 failed=0 skipped=0 refused=0
before target/blood/libvb_csv.dylib 399580 d428a8a4daae7ae7
before target/blood/vb_csv.h 1771 6de044d3e7dd4c0a
build rc=0
after  target/blood/libvb_csv.dylib 399580 d428a8a4daae7ae7
after  target/blood/vb_csv.h 1771 6de044d3e7dd4c0a
```

`blood test` again in a copy with no `.blood/` store and `BLOOD_NO_VERDICT_CACHE=1`: `ok listed=0 picked=18 executed=18 passed=18 failed=0 skipped=0 refused=0`

Harness (`VB_REQUIRE_BLOOD=1 cargo test --release -- --nocapture`):

```
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
damaged: 1334 taken
  export_logins: 5000 cases, 0 mismatches
test damaged_documents ... ok
differential, seed 1: 4325 of 5000 with a result, 53925 entries
  export_logins: 5000 cases, 0 mismatches
  logins_csv: 5000 cases, 0 mismatches
  export_logins: 5000 cases, 0 mismatches
  logins_csv: 5000 cases, 0 mismatches
test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.77s
test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.49s
test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
  export_logins: 760 cases, 0 mismatches
  logins_csv: 760 cases, 0 mismatches
  export_logins: 760 cases, 0 mismatches
  logins_csv: 760 cases, 0 mismatches
  export_logins: 760 cases, 0 mismatches
  logins_csv: 760 cases, 0 mismatches
test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.04s
wipe, control: result, copies left: 798059 1
wipe, ok: result, copies left: 798059 0
wipe, small: result, copies left: -2 0
wipe, bad: result, copies left: -1 0
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.87s
```

Vectors:

```
vectors rc=0
vectors: identical bytes
git: []
-rw-r--r--@ 1 dev  staff  2798195 Dec 24 18:18 vectors/csv.jsonl
```

Larger differential:

```
diff csv n=50000 seed=24681357
rc=0 16s
differential, seed 24681357: 43345 of 50000 with a result, 617238 entries
reference through C:
  export_logins: 50000 cases, 0 mismatches
  logins_csv: 50000 cases, 0 mismatches
blood:
  export_logins: 50000 cases, 0 mismatches
  logins_csv: 50000 cases, 0 mismatches
test blood_matches_the_reference ... ok
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 1 filtered out; finished in 15.65s
```

Mutation (see the note below for the change):

```
rc=101
test damaged_documents ... FAILED
test blood_matches_the_reference ... FAILED
test result: FAILED. 0 passed; 2 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.97s
test blood_round_trips ... FAILED
test result: FAILED. 1 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.48s
test blood_reproduces_the_vectors ... FAILED
test result: FAILED. 3 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.05s
  export_logins: 5000 cases, 31 mismatches
  export_logins: 5000 cases, 609 mismatches
  export_logins: 760 cases, 16 mismatches
  logins_csv: 5000 cases, 609 mismatches
  logins_csv: 760 cases, 16 mismatches
1218 of 10000 cases differ:
31 of 5000 cases differ:
32 of 1520 cases differ:
```

Vulti branch:

```
pin 3a7e3be2845832bea51aec62e04f9efe00a133e6 tip 3a7e3be2845832bea51aec62e04f9efe00a133e6 SAME
worktree HEAD 3a7e3be2845832bea51aec62e04f9efe00a133e6 before:[]
--lib csv: rc=0
test result: ok. 12 passed; 0 failed; 0 ignored; 0 measured; 95 filtered out; finished in 0.00s
--test csv_wipe: rc=0
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
after:[]
```

Timings, three runs:

```
csv (waited 0s)
-- run 1 | 19:04  up 12:31, 1 user, load averages: 7.54 11.73 14.42
5,000 logins: 1582530 bytes in, 869963 bytes out, 60 runs
Rust: median 4.725 ms, fastest 4.413 ms
  of which logins_csv alone: median 2.223 ms, fastest 1.937 ms
Blood: median 5.508 ms, fastest 5.082 ms
Blood / Rust: 1.17 (median), 1.15 (fastest)
-- run 2 | 19:04  up 12:31, 1 user, load averages: 7.50 11.65 14.38
5,000 logins: 1582530 bytes in, 869963 bytes out, 60 runs
Rust: median 4.486 ms, fastest 4.271 ms
  of which logins_csv alone: median 2.043 ms, fastest 1.906 ms
Blood: median 5.681 ms, fastest 5.046 ms
Blood / Rust: 1.27 (median), 1.18 (fastest)
-- run 3 | 19:04  up 12:31, 1 user, load averages: 7.50 11.65 14.38
5,000 logins: 1582530 bytes in, 869963 bytes out, 60 runs
Rust: median 4.381 ms, fastest 4.250 ms
  of which logins_csv alone: median 1.909 ms, fastest 1.871 ms
Blood: median 5.315 ms, fastest 5.002 ms
Blood / Rust: 1.21 (median), 1.18 (fastest)
```

Notes: mutation period 30 to 31 (csv.blood:189). Wipe test: its `control` run leaves one copy in the test program and must count 1. With `std.text.zeroize(mut e.password)` removed from a copy, the same program counted 32 left, so it does see Blood's heap. `tests/wipe.rs` has the path `../target/blood/libvb_csv.dylib` written in, so `VB_BLOOD_LIB_CSV` does not reach it.


## totp

Checks, in the repo, then the fresh library (`before` is the file that was there, `after` the rebuilt one):

```
blood check | rc=0 | 0s | ok: check
blood lint | rc=0 | 0s | ok: 0 lint findings
blood test | rc=0 | 1s | ok listed=0 picked=35 executed=27 passed=35 failed=0 skipped=0 refused=0 cached=8
blood test --release | rc=0 | 2s | ok listed=0 picked=35 executed=35 passed=35 failed=0 skipped=0 refused=0
before target/blood/libvb_totp.dylib 466013 ac7229a5573bb5f8
before target/blood/vb_totp.h 2590 b84b910d3d30c607
build rc=0
after  target/blood/libvb_totp.dylib 466013 ac7229a5573bb5f8
after  target/blood/vb_totp.h 2590 b84b910d3d30c607
```

`blood test` again in a copy with no `.blood/` store and `BLOOD_NO_VERDICT_CACHE=1`: `ok listed=0 picked=35 executed=35 passed=35 failed=0 skipped=0 refused=0`

Harness (`VB_REQUIRE_BLOOD=1 cargo test --release -- --nocapture`):

```
Blood on vectors/totp.txt: 2068 cases
  code_at: 834 cases, 0 mismatches
  fixed_value: 77 cases, 0 mismatches
  from_secret: 192 cases, 0 mismatches
  is_owner_marker: 170 cases, 0 mismatches
  join: 70 cases, 0 mismatches
  owner_marker: 1 cases, 0 mismatches
  parse_otpauth: 472 cases, 0 mismatches
  piece_for: 252 cases, 0 mismatches
Differential, seed 53759: 5000 cases (2178 with no result)
  code_at: 1809 cases, 0 mismatches
  fixed_value: 218 cases, 0 mismatches
  from_secret: 231 cases, 0 mismatches
  is_owner_marker: 242 cases, 0 mismatches
  join: 513 cases, 0 mismatches
  parse_otpauth: 1492 cases, 0 mismatches
  piece_for: 495 cases, 0 mismatches
test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.50s
nothing                                  heap 0 freed 0 stack 0
code_at, SHA-1                           heap 0 freed 0 stack 0
code_at, SHA-256                         heap 0 freed 0 stack 0
code_at, SHA-512                         heap 0 freed 0 stack 0
code_at, a fixed value                   heap 0 freed 0 stack 0
a stored code with escapes in its secret heap 0 freed 0 stack 0
a stored code that does not read         heap 0 freed 0 stack 0
a stored code, half a surrogate in it    heap 0 freed 0 stack 0
is_owner_marker                          heap 0 freed 0 stack 0
from_secret                              heap 0 freed 0 stack 0
from_secret, a letter too many           heap 0 freed 0 stack 0
from_secret, a wrong letter              heap 0 freed 0 stack 0
parse_otpauth                            heap 0 freed 0 stack 0
parse_otpauth, a refused link            heap 0 freed 0 stack 0
fixed_value                              heap 0 freed 0 stack 0
piece_for                                heap 0 freed 0 stack 0
join                                     heap 0 freed 0 stack 0
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 5.67s
```

Vectors:

```
vectors rc=0
vectors: identical bytes
git: []
-rw-r--r--@ 1 dev  staff  639138 Dec 24 18:18 vectors/totp.txt
```

Larger differential:

```
diff totp n=50000 seed=24681357
rc=0 0s
Differential, seed 24681357: 50000 cases (21251 with no result)
  code_at: 17633 cases, 0 mismatches
  fixed_value: 2507 cases, 0 mismatches
  from_secret: 2542 cases, 0 mismatches
  is_owner_marker: 2493 cases, 0 mismatches
  join: 4963 cases, 0 mismatches
  parse_otpauth: 14974 cases, 0 mismatches
  piece_for: 4888 cases, 0 mismatches
test blood_matches_on_random_cases ... ok
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 4 filtered out; finished in 0.18s
```

Mutation (see the note below for the change):

```
rc=101
test blood_reproduces_the_vectors ... FAILED
test blood_matches_on_random_cases ... FAILED
test result: FAILED. 3 passed; 2 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.54s
  code_at: 1809 cases, 365 mismatches
  code_at: 834 cases, 409 mismatches
  from_secret: 192 cases, 23 mismatches
  from_secret: 231 cases, 64 mismatches
  join: 513 cases, 114 mismatches
  join: 70 cases, 12 mismatches
  parse_otpauth: 1492 cases, 44 mismatches
  parse_otpauth: 472 cases, 20 mismatches
```

Vulti branch:

```
pin 5c9db3517de212527bc3c5ffb2d1bc200d0f8ede tip 5c9db3517de212527bc3c5ffb2d1bc200d0f8ede SAME
worktree HEAD 5c9db3517de212527bc3c5ffb2d1bc200d0f8ede before:[]
--lib totp: rc=0
test result: ok. 22 passed; 0 failed; 0 ignored; 0 measured; 89 filtered out; finished in 1.70s
--test totp_wipe --test codes: rc=0
test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.04s
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
after:[]
```

Timings, three runs:

```
totp (waited 0s)
-- run 1 | 19:04  up 12:31, 1 user, load averages: 7.50 11.65 14.38
totp seam, macos aarch64: a call, from 41 runs of 1000 calls after 5 warm-up runs
| Operation | Rust median | Rust fastest | Blood median | Blood fastest | Blood / Rust (median) |
|---|---:|---:|---:|---:|---:|
| code_at, SHA-1 | 482 ns | 468 ns | 477 ns | 466 ns | 0.99x |
| code_at, SHA-256 | 753 ns | 745 ns | 480 ns | 466 ns | 0.64x |
| code_at, SHA-512 | 931 ns | 902 ns | 688 ns | 685 ns | 0.74x |
| parse_otpauth | 786 ns | 771 ns | 467 ns | 463 ns | 0.59x |
| parse_otpauth, 32 KB URI | 49662 ns | 46933 ns | 38324 ns | 36001 ns | 0.77x |
| piece_for | 996 ns | 986 ns | 617 ns | 606 ns | 0.62x |
| join | 785 ns | 766 ns | 1063 ns | 1030 ns | 1.35x |
Traps in the timed calls: 0
-- run 2 | 19:04  up 12:31, 1 user, load averages: 7.21 11.52 14.31
totp seam, macos aarch64: a call, from 41 runs of 1000 calls after 5 warm-up runs
| Operation | Rust median | Rust fastest | Blood median | Blood fastest | Blood / Rust (median) |
|---|---:|---:|---:|---:|---:|
| code_at, SHA-1 | 494 ns | 491 ns | 471 ns | 463 ns | 0.95x |
| code_at, SHA-256 | 776 ns | 768 ns | 501 ns | 490 ns | 0.65x |
| code_at, SHA-512 | 942 ns | 873 ns | 635 ns | 631 ns | 0.67x |
| parse_otpauth | 756 ns | 749 ns | 451 ns | 443 ns | 0.60x |
| parse_otpauth, 32 KB URI | 48896 ns | 47116 ns | 37561 ns | 35932 ns | 0.77x |
| piece_for | 978 ns | 954 ns | 604 ns | 593 ns | 0.62x |
| join | 749 ns | 716 ns | 1060 ns | 1017 ns | 1.42x |
Traps in the timed calls: 0
-- run 3 | 19:04  up 12:32, 1 user, load averages: 6.88 11.38 14.25
totp seam, macos aarch64: a call, from 41 runs of 1000 calls after 5 warm-up runs
| Operation | Rust median | Rust fastest | Blood median | Blood fastest | Blood / Rust (median) |
|---|---:|---:|---:|---:|---:|
| code_at, SHA-1 | 494 ns | 486 ns | 505 ns | 488 ns | 1.02x |
| code_at, SHA-256 | 794 ns | 781 ns | 474 ns | 472 ns | 0.60x |
| code_at, SHA-512 | 876 ns | 856 ns | 643 ns | 639 ns | 0.73x |
| parse_otpauth | 747 ns | 720 ns | 470 ns | 455 ns | 0.63x |
| parse_otpauth, 32 KB URI | 50967 ns | 46176 ns | 38588 ns | 36601 ns | 0.76x |
| piece_for | 966 ns | 951 ns | 609 ns | 600 ns | 0.63x |
| join | 724 ns | 716 ns | 1038 ns | 1021 ns | 1.43x |
Traps in the timed calls: 0
```

Notes: mutation `held >= 8` to `> 8` (totp.blood:359). The wipe check has **no planted secret**: its row "nothing" expects 0. By itself it does not show that the scan can find anything. With one wipe removed (totp.blood:407) it reported `parse_otpauth heap 9` and exit 1, so it works. It too has the library path written in.


## item

Checks, in the repo, then the fresh library (`before` is the file that was there, `after` the rebuilt one):

```
blood check | rc=0 | 0s | ok: check
blood lint | rc=0 | 0s | ok: 0 lint findings
blood test | rc=0 | 1s | ok listed=0 picked=19 executed=18 passed=19 failed=0 skipped=0 refused=0 cached=1
blood test --release | rc=0 | 2s | ok listed=0 picked=19 executed=19 passed=19 failed=0 skipped=0 refused=0
before target/blood/libvb_item.dylib 317725 8efbbc0fe7f40736
before target/blood/vb_item.h 3177 a3e36b09074c1bd6
build rc=0
after  target/blood/libvb_item.dylib 317725 8efbbc0fe7f40736
after  target/blood/vb_item.h 3177 a3e36b09074c1bd6
```

`blood test` again in a copy with no `.blood/` store and `BLOOD_NO_VERDICT_CACHE=1`: `ok listed=0 picked=19 executed=19 passed=19 failed=0 skipped=0 refused=0`

Harness (`VB_REQUIRE_BLOOD=1 cargo test --release -- --nocapture`):

```
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
  auto_title: 364 cases, 0 mismatches (0 traps)
  card_network: 404 cases, 0 mismatches (0 traps)
  display_title: 396 cases, 0 mismatches (0 traps)
  field: 369 cases, 0 mismatches (0 traps)
  from_wifi_qr: 393 cases, 0 mismatches (0 traps)
  id_name: 378 cases, 0 mismatches (0 traps)
  json: 387 cases, 0 mismatches (0 traps)
  kind: 408 cases, 0 mismatches (0 traps)
  photo_label: 370 cases, 0 mismatches (0 traps)
  photos: 371 cases, 0 mismatches (0 traps)
  search_text: 411 cases, 0 mismatches (0 traps)
  wifi_qr: 371 cases, 0 mismatches (0 traps)
  with_photos: 378 cases, 0 mismatches (0 traps)
test blood_agrees_on_random_cases ... ok
  lower-case, 512 characters each: 2172 cases, 0 mismatches (0 traps)
  trim and split: 1112064 cases, 0 mismatches (0 traps)
  words: 1112064 cases, 0 mismatches (0 traps)
test blood_agrees_on_every_character ... ok
test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 2.78s
Blood against vectors/item.jsonl, 1373 cases:
  auto_title: 131 cases, 0 mismatches (0 traps)
  card_network: 126 cases, 0 mismatches (0 traps)
  constants: 1 cases, 0 mismatches (0 traps)
  display_title: 161 cases, 0 mismatches (0 traps)
  field: 76 cases, 0 mismatches (0 traps)
  from_wifi_qr: 136 cases, 0 mismatches (0 traps)
  id_name: 62 cases, 0 mismatches (0 traps)
  json: 191 cases, 0 mismatches (0 traps)
  kind: 59 cases, 0 mismatches (0 traps)
  kinds: 1 cases, 0 mismatches (0 traps)
  photo_label: 100 cases, 0 mismatches (0 traps)
  photos: 56 cases, 0 mismatches (0 traps)
  search_text: 125 cases, 0 mismatches (0 traps)
  wifi_qr: 79 cases, 0 mismatches (0 traps)
  with_photos: 69 cases, 0 mismatches (0 traps)
test result: ok. 3 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.02s
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.09s
```

Vectors:

```
vectors rc=0
vectors: identical bytes
git: []
-rw-r--r--@ 1 dev  staff  2425931 Dec 24 18:19 vectors/item.jsonl
```

Larger differential:

```
diff item n=50000 seed=24681357
rc=0 3s
50000 random cases, seed 24681357, 36970 with a result:
  auto_title: 3824 cases, 0 mismatches (0 traps)
  card_network: 3792 cases, 0 mismatches (0 traps)
  display_title: 3812 cases, 0 mismatches (0 traps)
  field: 3922 cases, 0 mismatches (0 traps)
  from_wifi_qr: 3876 cases, 0 mismatches (0 traps)
  id_name: 3821 cases, 0 mismatches (0 traps)
  json: 3870 cases, 0 mismatches (0 traps)
  kind: 3845 cases, 0 mismatches (0 traps)
  photo_label: 3835 cases, 0 mismatches (0 traps)
  photos: 3838 cases, 0 mismatches (0 traps)
  search_text: 3906 cases, 0 mismatches (0 traps)
  wifi_qr: 3877 cases, 0 mismatches (0 traps)
  with_photos: 3782 cases, 0 mismatches (0 traps)
test blood_agrees_on_random_cases ... ok
every character:
  lower-case, 512 characters each: 2172 cases, 0 mismatches (0 traps)
  trim and split: 1112064 cases, 0 mismatches (0 traps)
  words: 1112064 cases, 0 mismatches (0 traps)
test blood_agrees_on_every_character ... ok
test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 2.44s
```

Mutation (see the note below for the change):

```
rc=101
test blood_agrees_on_random_cases ... FAILED
test blood_agrees_on_every_character ... FAILED
test result: FAILED. 0 passed; 2 failed; 0 ignored; 0 measured; 0 filtered out; finished in 2.74s
test both_keep_the_buffer_rules ... FAILED
test blood_reproduces_the_vectors ... FAILED
test result: FAILED. 1 passed; 2 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.03s
  auto_title: 131 cases, 36 mismatches (0 traps)
  auto_title: 364 cases, 62 mismatches (0 traps)
  display_title: 161 cases, 5 mismatches (0 traps)
  display_title: 396 cases, 40 mismatches (0 traps)
  photo_label: 100 cases, 3 mismatches (0 traps)
  photo_label: 370 cases, 13 mismatches (0 traps)
  trim and split: 1112064 cases, 25 mismatches (0 traps)
115 of 5000 cases differ:
```

Vulti branch:

```
pin 778e8406bad6ac835f19d2dc7fba30b56223d99e tip 778e8406bad6ac835f19d2dc7fba30b56223d99e SAME
worktree HEAD 778e8406bad6ac835f19d2dc7fba30b56223d99e before:[]
--lib item: rc=0
test result: ok. 17 passed; 0 failed; 0 ignored; 0 measured; 87 filtered out; finished in 0.02s
--test item_wipe --test items: rc=0
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.06s
after:[]
```

Timings, three runs:

```
item (waited 0s)
-- run 1 | 19:04  up 12:32, 1 user, load averages: 6.89 11.31 14.21
Median / fastest of 101 runs (each the mean of a batch) after 10 warm-up.
| Operation | Input | Rust, C seam | Blood, C seam | Blood / Rust |
|---|---:|---:|---:|---:|
| `json`, large ID | 70579 B | 121.21 / 119.88 us | 137.62 / 136.21 us | 1.14x |
| `photos`, large ID | 70579 B | 107.12 / 102.71 us | 71.79 / 70.04 us | 0.67x |
| `search_text`, large ID | 70579 B | 90.17 / 89.21 us | 68.83 / 67.42 us | 0.76x |
| `json`, card | 148 B | 0.78 / 0.69 us | 0.44 / 0.43 us | 0.57x |
| `display_title`, card | 148 B | 0.86 / 0.79 us | 0.44 / 0.42 us | 0.51x |
| `search_text`, card | 148 B | 1.01 / 0.98 us | 0.48 / 0.46 us | 0.47x |
| `from_wifi_qr`, a code | 154 B | 0.68 / 0.68 us | 0.83 / 0.79 us | 1.22x |
| `kinds`, the table | 0 B | 0.64 / 0.63 us | 0.55 / 0.54 us | 0.87x |
-- run 2 | 19:04  up 12:32, 1 user, load averages: 6.74 11.20 14.15
Median / fastest of 101 runs (each the mean of a batch) after 10 warm-up.
| Operation | Input | Rust, C seam | Blood, C seam | Blood / Rust |
|---|---:|---:|---:|---:|
| `json`, large ID | 70579 B | 130.71 / 121.50 us | 150.46 / 147.42 us | 1.15x |
| `photos`, large ID | 70579 B | 112.62 / 107.79 us | 75.96 / 75.42 us | 0.67x |
| `search_text`, large ID | 70579 B | 97.17 / 96.17 us | 75.62 / 74.88 us | 0.78x |
| `json`, card | 148 B | 0.75 / 0.73 us | 0.42 / 0.41 us | 0.56x |
| `display_title`, card | 148 B | 0.80 / 0.79 us | 0.43 / 0.42 us | 0.54x |
| `search_text`, card | 148 B | 1.05 / 0.93 us | 0.45 / 0.44 us | 0.43x |
| `from_wifi_qr`, a code | 154 B | 0.67 / 0.65 us | 0.79 / 0.77 us | 1.19x |
| `kinds`, the table | 0 B | 0.66 / 0.63 us | 0.57 / 0.55 us | 0.87x |
-- run 3 | 19:04  up 12:32, 1 user, load averages: 6.74 11.20 14.15
Median / fastest of 101 runs (each the mean of a batch) after 10 warm-up.
| Operation | Input | Rust, C seam | Blood, C seam | Blood / Rust |
|---|---:|---:|---:|---:|
| `json`, large ID | 70579 B | 126.17 / 122.25 us | 149.00 / 147.33 us | 1.18x |
| `photos`, large ID | 70579 B | 110.96 / 106.42 us | 76.12 / 72.50 us | 0.69x |
| `search_text`, large ID | 70579 B | 89.96 / 85.88 us | 66.42 / 65.54 us | 0.74x |
| `json`, card | 148 B | 0.69 / 0.67 us | 0.42 / 0.40 us | 0.60x |
| `display_title`, card | 148 B | 0.79 / 0.77 us | 0.43 / 0.41 us | 0.54x |
| `search_text`, card | 148 B | 1.01 / 0.92 us | 0.45 / 0.45 us | 0.45x |
| `from_wifi_qr`, a code | 154 B | 0.71 / 0.64 us | 0.82 / 0.80 us | 1.15x |
| `kinds`, the table | 0 B | 0.65 / 0.64 us | 0.56 / 0.54 us | 0.87x |
```

Notes: mutation `== IDENTITY` to `!=` (item.blood:388). Wipe test: a planted copy must count 1 and, wiped, 0. With `zeroize(mut e.value)` removed (item.blood:90) it failed: "wifi_qr, network: 1 left in all", "from_wifi_qr, a code: 1 left in all".


## idscan

Checks, in the repo, then the fresh library (`before` is the file that was there, `after` the rebuilt one):

```
blood check | rc=0 | 0s | ok: check
blood lint | rc=0 | 0s | ok: 0 lint findings
blood test | rc=0 | 3s | ok listed=0 picked=32 executed=29 passed=32 failed=0 skipped=0 refused=0 cached=3
blood test --release | rc=0 | 1s | ok listed=0 picked=32 executed=32 passed=32 failed=0 skipped=0 refused=0
before target/blood/libvb_idscan.dylib 333567 c57ad6a511f43a19
before target/blood/vb_idscan.h 1927 17c0fddd64e7e203
build rc=0
after  target/blood/libvb_idscan.dylib 333567 c57ad6a511f43a19
after  target/blood/vb_idscan.h 1927 17c0fddd64e7e203
```

`blood test` again in a copy with no `.blood/` store and `BLOOD_NO_VERDICT_CACHE=1`: `ok listed=0 picked=32 executed=32 passed=32 failed=0 skipped=0 refused=0`

Harness (`VB_REQUIRE_BLOOD=1 cargo test --release -- --nocapture`):

```
Blood library against the reference, 5000 random cases, seed 1
  aamva: 1667 cases, 0 mismatches
  mrz: 1667 cases, 0 mismatches
  printed: 1666 cases, 0 mismatches
  reference panics: 0, Blood traps: 0
test blood_agrees_with_the_reference_on_random_cases ... ok
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.52s
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 3.91s
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
Every character, Blood against the reference:
  aamva: 17376 cases, 0 mismatches
  printed: 2224122 cases, 0 mismatches
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 9.12s
Blood library against vectors/idscan.jsonl:
  aamva: 176 cases, 0 mismatches
  mrz: 371 cases, 0 mismatches
  printed: 173 cases, 0 mismatches
test result: ok. 3 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.01s
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.89s
```

Vectors:

```
vectors rc=0
vectors: identical bytes
git: []
-rw-r--r--@ 1 dev  staff  451463 Dec 24 18:19 vectors/idscan.jsonl
```

Larger differential:

```
diff idscan n=50000 seed=24681357
rc=0 1s
Blood library against the reference, 50000 random cases, seed 24681357
(items found: 3711 mrz, 10907 aamva, 8412 printed):
  aamva: 16667 cases, 0 mismatches
  mrz: 16667 cases, 0 mismatches
  printed: 16666 cases, 0 mismatches
  reference panics: 0, Blood traps: 0
test blood_agrees_with_the_reference_on_random_cases ... ok
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.61s
```

Mutation (see the note below for the change):

```
rc=101
test blood_agrees_with_the_reference_on_random_cases ... FAILED
test result: FAILED. 0 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.52s
test blood_reproduces_the_vectors ... FAILED
test result: FAILED. 2 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.02s
  printed: 1666 cases, 11 mismatches
  printed: 173 cases, 2 mismatches
11 of 5000 cases differ:
2 of 720 cases differ:
```

Vulti branch:

```
pin 76ab7eabb42cf56411ba63b2a9ec10b9e59d7842 tip 76ab7eabb42cf56411ba63b2a9ec10b9e59d7842 SAME
worktree HEAD 76ab7eabb42cf56411ba63b2a9ec10b9e59d7842 before:[]
--lib idscan: rc=0
test result: ok. 32 passed; 0 failed; 0 ignored; 0 measured; 82 filtered out; finished in 0.00s
--test idscan_wipe: rc=0
test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
after:[]
```

Timings, three runs:

```
idscan (waited 0s)
-- run 1 | 19:04  up 12:32, 1 user, load averages: 6.74 11.20 14.15
idscan seam, macos aarch64, release build, per call: median and fastest of 41 runs of 500 calls after 5 warm-up
| Operation | Input | Output | Implementation | Median | Fastest | Blood / Rust |
|---|---:|---:|---|---:|---:|---:|
| `mrz`: a passport page, 31 lines | 655 B | 181 B | Rust, C seam | 4.83 us | 4.77 us |  |
| `mrz`: a passport page, 31 lines | 655 B | 181 B | Blood, C seam | 4.69 us | 4.59 us | 0.97x |
| `aamva`: a US licence barcode, 24 elements | 303 B | 215 B | Rust, C seam | 1.87 us | 1.71 us |  |
| `aamva`: a US licence barcode, 24 elements | 303 B | 215 B | Blood, C seam | 0.97 us | 0.96 us | 0.52x |
| `printed`: a licence's two sides, 23 lines | 473 B | 219 B | Rust, C seam | 6.31 us | 6.08 us |  |
| `printed`: a licence's two sides, 23 lines | 473 B | 219 B | Blood, C seam | 4.53 us | 4.37 us | 0.72x |
-- run 2 | 19:04  up 12:32, 1 user, load averages: 6.74 11.20 14.15
idscan seam, macos aarch64, release build, per call: median and fastest of 41 runs of 500 calls after 5 warm-up
| Operation | Input | Output | Implementation | Median | Fastest | Blood / Rust |
|---|---:|---:|---|---:|---:|---:|
| `mrz`: a passport page, 31 lines | 655 B | 181 B | Rust, C seam | 4.87 us | 4.68 us |  |
| `mrz`: a passport page, 31 lines | 655 B | 181 B | Blood, C seam | 4.65 us | 4.55 us | 0.95x |
| `aamva`: a US licence barcode, 24 elements | 303 B | 215 B | Rust, C seam | 1.67 us | 1.64 us |  |
| `aamva`: a US licence barcode, 24 elements | 303 B | 215 B | Blood, C seam | 0.96 us | 0.95 us | 0.58x |
| `printed`: a licence's two sides, 23 lines | 473 B | 219 B | Rust, C seam | 6.20 us | 6.08 us |  |
| `printed`: a licence's two sides, 23 lines | 473 B | 219 B | Blood, C seam | 4.35 us | 4.24 us | 0.70x |
-- run 3 | 19:04  up 12:32, 1 user, load averages: 6.74 11.20 14.15
idscan seam, macos aarch64, release build, per call: median and fastest of 41 runs of 500 calls after 5 warm-up
| Operation | Input | Output | Implementation | Median | Fastest | Blood / Rust |
|---|---:|---:|---|---:|---:|---:|
| `mrz`: a passport page, 31 lines | 655 B | 181 B | Rust, C seam | 4.82 us | 4.73 us |  |
| `mrz`: a passport page, 31 lines | 655 B | 181 B | Blood, C seam | 4.68 us | 4.58 us | 0.97x |
| `aamva`: a US licence barcode, 24 elements | 303 B | 215 B | Rust, C seam | 1.82 us | 1.79 us |  |
| `aamva`: a US licence barcode, 24 elements | 303 B | 215 B | Blood, C seam | 1.01 us | 1.01 us | 0.56x |
| `printed`: a licence's two sides, 23 lines | 473 B | 219 B | Rust, C seam | 6.24 us | 6.12 us |  |
| `printed`: a licence's two sides, 23 lines | 473 B | 219 B | Blood, C seam | 4.31 us | 4.25 us | 0.69x |
```

Notes: mutation `letters < 2` to `< 3` (idscan.blood:898): 2 vectors, 11 of 5,000. Wipe test: a planted copy must be found and, wiped, not. With the seam's line wipe removed it failed ("after mrz: copies left", `[1, 0, 0, 0, 0, 0]`). It says itself that the stack is not searched.


## merge

Checks, in the repo, then the fresh library (`before` is the file that was there, `after` the rebuilt one):

```
blood check | rc=0 | 0s | ok: check
blood lint | rc=0 | 0s | ok: 0 lint findings
blood test | rc=0 | 2s | ok listed=0 picked=23 executed=14 passed=23 failed=0 skipped=0 refused=0 cached=9
blood test --release | rc=0 | 2s | ok listed=0 picked=23 executed=23 passed=23 failed=0 skipped=0 refused=0
before target/blood/libvb_merge.dylib 515614 9737225ea5db026f
before target/blood/vb_merge.h 2355 9e80761fc6707079
build rc=0
after  target/blood/libvb_merge.dylib 515614 9737225ea5db026f
after  target/blood/vb_merge.h 2355 9e80761fc6707079
```

`blood test` again in a copy with no `.blood/` store and `BLOOD_NO_VERDICT_CACHE=1`: `ok listed=0 picked=23 executed=23 passed=23 failed=0 skipped=0 refused=0`

Harness (`VB_REQUIRE_BLOOD=1 cargo test --release -- --nocapture`):

```
Blood against the reference, 5000 random cases, seed 1 (3792 with a result, 0 traps):
  combine: 980 cases, 0 mismatches
  compact: 513 cases, 0 mismatches
  entry: 725 cases, 0 mismatches
  stamp: 238 cases, 0 mismatches
  stamped: 737 cases, 0 mismatches
  versions: 1807 cases, 0 mismatches
test blood_agrees_with_the_reference_on_random_cases ... ok
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.78s
  reference: Found { triples: 20000, commute: 0, idempotent: 0, order: 0, associate: 308, values: 95, times: 45, rest: 168 }
  reference: Found { triples: 20000, commute: 0, idempotent: 0, order: 0, associate: 0, values: 0, times: 0, rest: 0 }
  reference: Found { triples: 20000, commute: 0, idempotent: 0, order: 0, associate: 0, values: 0, times: 0, rest: 0 }
  Blood:     Found { triples: 20000, commute: 0, idempotent: 0, order: 0, associate: 308, values: 95, times: 45, rest: 168 }, 0 traps
  Blood:     Found { triples: 20000, commute: 0, idempotent: 0, order: 0, associate: 0, values: 0, times: 0, rest: 0 }, 0 traps
  Blood:     Found { triples: 20000, commute: 0, idempotent: 0, order: 0, associate: 0, values: 0, times: 0, rest: 0 }, 0 traps
test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 14.91s
test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
Blood against the vectors, 1000 cases:
  combine: 182 cases, 0 mismatches
  compact: 68 cases, 0 mismatches
  entry: 143 cases, 0 mismatches
  stamp: 47 cases, 0 mismatches
  stamped: 101 cases, 0 mismatches
  versions: 459 cases, 0 mismatches
  combine: 182 cases, 0 mismatches
  compact: 68 cases, 0 mismatches
  entry: 143 cases, 0 mismatches
  stamp: 47 cases, 0 mismatches
  stamped: 101 cases, 0 mismatches
  versions: 459 cases, 0 mismatches
  combine: 182 cases, 0 mismatches
  compact: 68 cases, 0 mismatches
  entry: 143 cases, 0 mismatches
  stamp: 47 cases, 0 mismatches
  stamped: 101 cases, 0 mismatches
  versions: 459 cases, 0 mismatches
test result: ok. 3 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.05s
```

Vectors:

```
vectors rc=0
vectors: identical bytes
git: []
-rw-r--r--@ 1 dev  staff  2894707 Dec 24 18:20 vectors/merge.jsonl
```

Larger differential:

```
diff merge n=50000 seed=24681357
rc=0 3s
Blood against the reference, 50000 random cases, seed 24681357 (38380 with a result, 0 traps):
  combine: 10097 cases, 0 mismatches
  compact: 4962 cases, 0 mismatches
  entry: 7601 cases, 0 mismatches
  stamp: 2466 cases, 0 mismatches
  stamped: 7354 cases, 0 mismatches
  versions: 17520 cases, 0 mismatches
test blood_agrees_with_the_reference_on_random_cases ... ok
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 2.99s
```

Mutation (see the note below for the change):

```
rc=101
test blood_agrees_with_the_reference_on_random_cases ... FAILED
test result: FAILED. 0 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.73s
test on_versions_some_deleted ... FAILED
test on_any_versions_not_deleted ... FAILED
test on_edits_made_apart ... FAILED
test result: FAILED. 2 passed; 3 failed; 0 ignored; 0 measured; 0 filtered out; finished in 16.20s
test return_codes ... FAILED
test result: FAILED. 1 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
test blood_reproduces_the_vectors ... FAILED
test result: FAILED. 2 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.05s
  versions: 1807 cases, 494 mismatches
  versions: 459 cases, 147 mismatches
147 of 1000 cases differ:
494 of 5000 cases differ:
```

Vulti branch:

```
pin f20e784a2b7b257c1c3a31df6af47d34f3cd4f42 tip f20e784a2b7b257c1c3a31df6af47d34f3cd4f42 SAME
worktree HEAD f20e784a2b7b257c1c3a31df6af47d34f3cd4f42 before:[]
--lib merge: rc=0
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 97 filtered out; finished in 0.00s
--test merge --test merge_fleet --test merge_wipe --test sync: rc=0
test result: ok. 9 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.86s
test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 13.42s
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
test result: ok. 21 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.17s
after:[]
```

Timings, three runs:

```
merge (waited 0s)
-- run 1 | 19:04  up 12:32, 1 user, load averages: 6.68 11.11 14.10
microseconds a call, median (fastest) of 60 runs of 200 calls
| case | input bytes | Rust | Blood | ratio of medians (of fastest) |
|---|---|---|---|---|
| entry: one login read and written | 2020 | 4.23 (4.06) | 3.99 (3.93) | 0.94 (0.97) |
| versions: 6 of a login, edits apart | 12127 | 24.33 (23.14) | 24.94 (23.96) | 1.03 (1.04) |
| versions: 6 with 20 KB of notes | 132621 | 76.06 (72.28) | 91.61 (85.88) | 1.20 (1.19) |
| versions: 6 without change times, all ties | 10440 | 19.81 (17.28) | 21.95 (19.19) | 1.11 (1.11) |
| combine: a login added twice | 3419 | 9.38 (8.91) | 9.72 (9.55) | 1.04 (1.07) |
-- run 2 | 19:04  up 12:32, 1 user, load averages: 6.62 11.03 14.06
microseconds a call, median (fastest) of 60 runs of 200 calls
| case | input bytes | Rust | Blood | ratio of medians (of fastest) |
|---|---|---|---|---|
| entry: one login read and written | 2020 | 4.18 (4.01) | 4.01 (3.97) | 0.96 (0.99) |
| versions: 6 of a login, edits apart | 12127 | 24.12 (23.35) | 24.43 (23.76) | 1.01 (1.02) |
| versions: 6 with 20 KB of notes | 132621 | 81.45 (72.70) | 88.64 (84.75) | 1.09 (1.17) |
| versions: 6 without change times, all ties | 10440 | 17.61 (17.36) | 19.25 (18.85) | 1.09 (1.09) |
| combine: a login added twice | 3419 | 9.30 (9.21) | 10.04 (9.77) | 1.08 (1.06) |
-- run 3 | 19:04  up 12:32, 1 user, load averages: 6.62 11.03 14.06
microseconds a call, median (fastest) of 60 runs of 200 calls
| case | input bytes | Rust | Blood | ratio of medians (of fastest) |
|---|---|---|---|---|
| entry: one login read and written | 2020 | 4.05 (3.97) | 4.07 (3.92) | 1.00 (0.99) |
| versions: 6 of a login, edits apart | 12127 | 24.14 (23.25) | 23.97 (23.84) | 0.99 (1.03) |
| versions: 6 with 20 KB of notes | 132621 | 73.23 (71.79) | 87.20 (84.47) | 1.19 (1.18) |
| versions: 6 without change times, all ties | 10440 | 18.12 (17.50) | 19.26 (18.96) | 1.06 (1.08) |
| combine: a login added twice | 3419 | 9.77 (9.02) | 9.97 (9.52) | 1.02 (1.06) |
```

Notes: mutation `created_at ==` to `!=` (merge.blood:435). 308 of 20,000 triples with a deletion do not associate, the same on both sides; the test allows exactly that and HARDENING.md says so. No memory-wipe test of the Blood library. `vb_merge_combine` is given the domains by the caller: Blood has no public-suffix list, so an unlisted name is VB_NONE where the reference answers (documented, tested).


## code_import

Checks, in the repo, then the fresh library (`before` is the file that was there, `after` the rebuilt one):

```
blood check | rc=0 | 0s | ok: check
blood lint | rc=0 | 0s | ok: 0 lint findings
blood test | rc=0 | 1s | ok listed=0 picked=22 executed=21 passed=22 failed=0 skipped=0 refused=0 cached=1
blood test --release | rc=0 | 2s | ok listed=0 picked=22 executed=22 passed=22 failed=0 skipped=0 refused=0
before target/blood/libvb_code_import.dylib 465844 0d5ec478430767c8
before target/blood/vb_code_import.h 1995 1054289baa26b9d0
build rc=0
after  target/blood/libvb_code_import.dylib 465844 0d5ec478430767c8
after  target/blood/vb_code_import.h 1995 1054289baa26b9d0
```

`blood test` again in a copy with no `.blood/` store and `BLOOD_NO_VERDICT_CACHE=1`: `ok listed=0 picked=22 executed=22 passed=22 failed=0 skipped=0 refused=0`

Harness (`VB_REQUIRE_BLOOD=1 cargo test --release -- --nocapture`):

```
test blood_lower_cases_every_character_as_rust_does ... ignored
  export: 1708 cases, 0 mismatches
  migration: 798 cases, 0 mismatches
  plan: 234 cases, 0 mismatches
  export: 854 cases, 0 mismatches
  migration: 399 cases, 0 mismatches
  plan: 117 cases, 0 mismatches
seed 1: 5000 cases, 3756 damaged, 0 reference panics
  export: 2723 cases, 0 mismatches
  migration: 1800 cases, 0 mismatches
  plan: 477 cases, 0 mismatches
test blood_agrees_on_random_cases ... ok
test result: ok. 6 passed; 0 failed; 1 ignored; 0 measured; 0 filtered out; finished in 0.53s
8071 kept alike, 3755 refused alike; by letters past a multiple of 8: [1449, 1486, 2409, 1362, 1304, 1307, 1254, 1255]; Blood: true
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.07s
```

Vectors:

```
vectors rc=0
vectors: identical bytes
git: []
-rw-r--r--@ 1 dev  staff  2728995 Dec 24 18:20 vectors/code_import.jsonl
```

Larger differential:

```
diff code_import n=50000 seed=24681357
rc=0 0s
seed 24681357: 50000 cases, 37538 damaged, 0 reference panics
  export: 26843 cases, 0 mismatches
  migration: 18082 cases, 0 mismatches
  plan: 5075 cases, 0 mismatches
{("export", "EncryptedCodeExport"): 460, ("export", "NotCodeExport"): 16648, ("export", "read, no codes"): 7642, ("export", "read, with codes"): 2093, ("migration", "NotCodeExport"): 13100, ("migration", "no result"): 758, ("migra
test blood_agrees_on_random_cases ... ok
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 6 filtered out; finished in 0.37s
```

Mutation (see the note below for the change):

```
rc=0
```

Vulti branch:

```
pin 6fa515bb662469060908d6390f4b4b7eca37f335 tip 6fa515bb662469060908d6390f4b4b7eca37f335 SAME
worktree HEAD 6fa515bb662469060908d6390f4b4b7eca37f335 before:[]
--lib code_import: rc=0
test result: ok. 3 passed; 0 failed; 0 ignored; 0 measured; 95 filtered out; finished in 0.00s
--test code_import --test code_import_wipe: rc=0
test result: ok. 29 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.14s
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
after:[]
```

Timings, three runs:

```
code_import (waited 0s)
-- run 1 | 19:05  up 12:32, 1 user, load averages: 6.89 11.01 14.03
| Input | Bytes in | Rust median | Rust fastest | Blood median | Blood fastest | Blood / Rust (median) |
|---|---:|---:|---:|---:|---:|---:|
| migration: 1,000 codes in one link | 94611 | 0.491 ms | 0.489 ms | 0.353 ms | 0.349 ms | 0.72 |
| export: Aegis, 1,000 codes | 286872 | 0.763 ms | 0.754 ms | 0.478 ms | 0.469 ms | 0.63 |
| export: 2FAS, 1,000 codes | 326381 | 0.821 ms | 0.801 ms | 0.495 ms | 0.490 ms | 0.60 |
| export: 1,000 otpauth lines | 139670 | 0.433 ms | 0.413 ms | 0.325 ms | 0.315 ms | 0.75 |
| plan: 200 codes, 1,000 logins | 230607 | 1.369 ms | 1.292 ms | 1.125 ms | 1.075 ms | 0.82 |
-- run 2 | 19:05  up 12:32, 1 user, load averages: 6.89 11.01 14.03
| Input | Bytes in | Rust median | Rust fastest | Blood median | Blood fastest | Blood / Rust (median) |
|---|---:|---:|---:|---:|---:|---:|
| migration: 1,000 codes in one link | 94611 | 0.506 ms | 0.477 ms | 0.357 ms | 0.350 ms | 0.70 |
| export: Aegis, 1,000 codes | 286872 | 0.770 ms | 0.749 ms | 0.503 ms | 0.472 ms | 0.65 |
| export: 2FAS, 1,000 codes | 326381 | 0.855 ms | 0.820 ms | 0.499 ms | 0.494 ms | 0.58 |
| export: 1,000 otpauth lines | 139670 | 0.440 ms | 0.420 ms | 0.324 ms | 0.311 ms | 0.74 |
| plan: 200 codes, 1,000 logins | 230607 | 1.382 ms | 1.287 ms | 1.124 ms | 1.083 ms | 0.81 |
-- run 3 | 19:05  up 12:32, 1 user, load averages: 7.06 10.98 14.00
| Input | Bytes in | Rust median | Rust fastest | Blood median | Blood fastest | Blood / Rust (median) |
|---|---:|---:|---:|---:|---:|---:|
| migration: 1,000 codes in one link | 94611 | 0.494 ms | 0.470 ms | 0.357 ms | 0.350 ms | 0.72 |
| export: Aegis, 1,000 codes | 286872 | 0.761 ms | 0.743 ms | 0.472 ms | 0.467 ms | 0.62 |
| export: 2FAS, 1,000 codes | 326381 | 0.825 ms | 0.809 ms | 0.494 ms | 0.487 ms | 0.60 |
| export: 1,000 otpauth lines | 139670 | 0.415 ms | 0.411 ms | 0.308 ms | 0.305 ms | 0.74 |
| plan: 200 codes, 1,000 logins | 230607 | 1.353 ms | 1.300 ms | 1.116 ms | 1.078 ms | 0.82 |
```

Notes: **First mutation survived**: `held >= 5` to `held > 5` in `encode_base32` (code_import.blood:327). It is an equivalent change (the five bits are written by the next byte or by the last line), so no test could fail. A second, `secret.len() >= 8` to `> 8` (line 261), was caught by **one** vector of 1,370 and by none of the 5,000 random cases. The `#[ignore]`d test was run: `lower: 695040 cases, 0 mismatches`. The memory check `harness-code_import/wipe/check.c` is **not run by `cargo test`**: no test file builds it. By hand: 23 rows, `heap 0 freed 0`, exit 0. It has no planted secret; with one wipe removed (line 83) it showed `heap 9` and exit 1.


## health

Checks, in the repo, then the fresh library (`before` is the file that was there, `after` the rebuilt one):

```
blood check | rc=0 | 0s | ok: check
blood lint | rc=0 | 0s | ok: 0 lint findings
blood test | rc=0 | 1s | ok listed=0 picked=26 executed=8 passed=26 failed=0 skipped=0 refused=0 cached=18
blood test --release | rc=0 | 2s | ok listed=0 picked=26 executed=26 passed=26 failed=0 skipped=0 refused=0
before target/blood/libvb_health.dylib 581839 f165ea015f76a094
before target/blood/vb_health.h 2735 ae863c33c0301de6
build rc=0
after  target/blood/libvb_health.dylib 581839 f165ea015f76a094
after  target/blood/vb_health.h 2735 ae863c33c0301de6
```

`blood test` again in a copy with no `.blood/` store and `BLOOD_NO_VERDICT_CACHE=1`: `ok listed=0 picked=26 executed=26 passed=26 failed=0 skipped=0 refused=0`

Harness (`VB_REQUIRE_BLOOD=1 cargo test --release -- --nocapture`):

```
Blood against the reference, seed 1, 3000 vaults (4115 cases with no result):
  analyze: 8000 cases, 0 mismatches
  analyze_with_usage: 3000 cases, 0 mismatches
  breach_count: 1497 cases, 0 mismatches
  breach_prefix: 532 cases, 0 mismatches
  breach_prefixes: 3000 cases, 0 mismatches
  change_password_url: 1009 cases, 0 mismatches
  estimate_bits: 1966 cases, 0 mismatches
test blood_agrees_with_the_reference ... ok
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 11.17s
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.22s
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
Blood against the vectors:
  analyze: 255 cases, 0 mismatches
  analyze_with_usage: 140 cases, 0 mismatches
  breach_count: 61 cases, 0 mismatches
  breach_prefix: 98 cases, 0 mismatches
  breach_prefixes: 31 cases, 0 mismatches
  change_password_url: 40 cases, 0 mismatches
  estimate_bits: 177 cases, 0 mismatches
test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.30s
```

Vectors:

```
vectors rc=0
vectors: identical bytes
git: []
-rw-r--r--@ 1 dev  staff  3752200 Dec 24 18:21 vectors/health.jsonl
```

Larger differential:

```
diff health n=50000 seed=24681357
rc=0 93s
test blood_agrees_with_the_reference has been running for over 60 seconds
Blood against the reference, seed 24681357, 20000 vaults (39112 cases with no result):
  analyze: 70000 cases, 0 mismatches
  analyze_with_usage: 20000 cases, 0 mismatches
  breach_count: 14886 cases, 0 mismatches
  breach_prefix: 5011 cases, 0 mismatches
  breach_prefixes: 20000 cases, 0 mismatches
  change_password_url: 9953 cases, 0 mismatches
  estimate_bits: 20154 cases, 0 mismatches
  reused, weak, no code, old, breached, unused, checked, at risk: [161053, 209920, 259490, 109053, 43009, 46684, 486842, 353823]
test blood_agrees_with_the_reference ... ok
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 92.63s
```

Mutation (see the note below for the change):

```
rc=101
test blood_agrees_with_the_reference ... FAILED
test result: FAILED. 0 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out; finished in 11.22s
test blood_reproduces_the_vectors ... FAILED
test result: FAILED. 1 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.30s
  analyze: 255 cases, 3 mismatches
  analyze: 8000 cases, 246 mismatches
  analyze_with_usage: 140 cases, 8 mismatches
  analyze_with_usage: 3000 cases, 228 mismatches
  estimate_bits: 177 cases, 4 mismatches
  estimate_bits: 1966 cases, 52 mismatches
15 of 802 cases differ:
526 of 19004 cases differ:
```

Vulti branch:

```
pin d623a1804047b30bdb614986b6625c6cf07f4876 tip d623a1804047b30bdb614986b6625c6cf07f4876 SAME
worktree HEAD d623a1804047b30bdb614986b6625c6cf07f4876 before:[]
--lib health: rc=0
test result: ok. 24 passed; 0 failed; 0 ignored; 0 measured; 89 filtered out; finished in 0.06s
--test health_memory: rc=0
test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.61s
after:[]
```

Timings, three runs:

```
health (waited 0s)
-- run 1 | 19:05  up 12:32, 1 user, load averages: 7.06 10.98 14.00
health seam, median and fastest of 31 runs after 3 warm-up
| Call | Input | Rust, C seam: median (fastest) | Blood, C seam: median (fastest) | Blood / Rust |
|---|---:|---:|---:|---:|
| analyze_with_usage, 5,000 logins, replies for a tenth, 3 records | 17155622 B | 89.223 ms (86.451 ms) | 62.062 ms (60.601 ms) | 0.70 (0.70) |
| analyze, the same logins, no replies | 1454601 B | 79.476 ms (77.591 ms) | 52.674 ms (51.924 ms) | 0.66 (0.67) |
| breach_prefixes, the same logins | 1454597 B | 4.032 ms (3.910 ms) | 3.413 ms (3.274 ms) | 0.85 (0.84) |
| analyze, no logins | 8 B | 0.000 ms (0.000 ms) | 0.019 ms (0.019 ms) | 116.77 (154.34) |
| estimate_bits, 13 characters | 13 B | 0.006 ms (0.006 ms) | 0.022 ms (0.022 ms) | 3.66 (3.69) |
| estimate_bits, 20,000 characters | 20006 B | 1.054 ms (1.051 ms) | 1.239 ms (1.236 ms) | 1.18 (1.18) |
-- run 2 | 19:05  up 12:32, 1 user, load averages: 6.58 10.75 13.88
health seam, median and fastest of 31 runs after 3 warm-up
| Call | Input | Rust, C seam: median (fastest) | Blood, C seam: median (fastest) | Blood / Rust |
|---|---:|---:|---:|---:|
| analyze_with_usage, 5,000 logins, replies for a tenth, 3 records | 17155622 B | 88.542 ms (86.597 ms) | 62.694 ms (60.944 ms) | 0.71 (0.70) |
| analyze, the same logins, no replies | 1454601 B | 80.672 ms (78.243 ms) | 54.122 ms (52.230 ms) | 0.67 (0.67) |
| breach_prefixes, the same logins | 1454597 B | 4.113 ms (3.930 ms) | 3.397 ms (3.288 ms) | 0.83 (0.84) |
| analyze, no logins | 8 B | 0.000 ms (0.000 ms) | 0.019 ms (0.018 ms) | 112.28 (142.67) |
| estimate_bits, 13 characters | 13 B | 0.006 ms (0.006 ms) | 0.020 ms (0.020 ms) | 3.48 (3.50) |
| estimate_bits, 20,000 characters | 20006 B | 1.053 ms (1.052 ms) | 1.234 ms (1.229 ms) | 1.17 (1.17) |
-- run 3 | 19:05  up 12:32, 1 user, load averages: 7.76 10.87 13.89
health seam, median and fastest of 31 runs after 3 warm-up
| Call | Input | Rust, C seam: median (fastest) | Blood, C seam: median (fastest) | Blood / Rust |
|---|---:|---:|---:|---:|
| analyze_with_usage, 5,000 logins, replies for a tenth, 3 records | 17155622 B | 88.088 ms (86.831 ms) | 61.694 ms (60.642 ms) | 0.70 (0.70) |
| analyze, the same logins, no replies | 1454601 B | 79.490 ms (77.961 ms) | 52.413 ms (51.748 ms) | 0.66 (0.66) |
| breach_prefixes, the same logins | 1454597 B | 4.303 ms (4.019 ms) | 3.548 ms (3.352 ms) | 0.82 (0.83) |
| analyze, no logins | 8 B | 0.000 ms (0.000 ms) | 0.020 ms (0.020 ms) | 121.26 (160.33) |
| estimate_bits, 13 characters | 13 B | 0.006 ms (0.006 ms) | 0.021 ms (0.021 ms) | 3.38 (3.38) |
| estimate_bits, 20,000 characters | 20006 B | 1.068 ms (1.061 ms) | 1.243 ms (1.233 ms) | 1.16 (1.16) |
```

Notes: mutation `len >= 3` to `> 3` (health.blood:484). The larger run also took `VB_DIFF_VAULTS=20000`. No memory-wipe test of the Blood library.


## behind

Checks, in the repo, then the fresh library (`before` is the file that was there, `after` the rebuilt one):

```
blood check | rc=0 | 0s | ok: check
blood lint | rc=0 | 0s | ok: 0 lint findings
blood test | rc=0 | 0s | ok listed=0 picked=16 executed=0 passed=16 failed=0 skipped=0 refused=0 cached=16
blood test --release | rc=0 | 1s | ok listed=0 picked=16 executed=16 passed=16 failed=0 skipped=0 refused=0
before target/blood/libvb_behind.dylib 383295 9457e79f07064e2a
before target/blood/vb_behind.h 2415 48291c904f57677b
build rc=0
after  target/blood/libvb_behind.dylib 383295 9457e79f07064e2a
after  target/blood/vb_behind.h 2415 48291c904f57677b
```

`blood test` again in a copy with no `.blood/` store and `BLOOD_NO_VERDICT_CACHE=1`: `ok listed=0 picked=16 executed=16 passed=16 failed=0 skipped=0 refused=0`

Harness (`VB_REQUIRE_BLOOD=1 cargo test --release -- --nocapture`):

```
test result: ok. 3 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.51s
Blood against vectors/behind.tsv, 2878 cases, 0 traps:
  of_devices: 212 cases, 0 mismatches
  of_entries: 1779 cases, 0 mismatches
  unrecorded_devices: 148 cases, 0 mismatches
  unseen_devices: 226 cases, 0 mismatches
  written_over: 513 cases, 0 mismatches
Blood against the Rust reference, 10000 random cases, seed 1 (1086 VB_NONE), 0 traps:
  of_devices: 1648 cases, 0 mismatches
  of_entries: 3346 cases, 0 mismatches
  unrecorded_devices: 1646 cases, 0 mismatches
  unseen_devices: 1719 cases, 0 mismatches
  written_over: 1641 cases, 0 mismatches
test blood_agrees_with_the_reference_on_random_cases ... ok
Blood on every combination, one to six devices, 0 traps:
  of_entries: 299592 cases, 0 mismatches
test blood_agrees_on_every_combination_of_watermarks ... ok
test result: ok. 6 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.68s
60 sealed vaults, 276 device records, 156 with no watermark, 139 written over a later one, 78 deletions: reconcile and the copy agree, in two orders
test result: ok. 3 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.98s
test blood_reads_very_deep_notes_as_the_reference ... ok
test result: ok. 3 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.10s
```

Vectors:

```
vectors rc=0
vectors: identical bytes
git: []
-rw-r--r--@ 1 dev  staff  1793533 Dec 24 18:22 vectors/behind.tsv
```

Larger differential:

```
diff behind n=50000 seed=24681357
rc=0 0s
Blood against the Rust reference, 50000 random cases, seed 24681357 (5429 VB_NONE), 0 traps:
  of_devices: 8343 cases, 0 mismatches
  of_entries: 16782 cases, 0 mismatches
  unrecorded_devices: 8279 cases, 0 mismatches
  unseen_devices: 8442 cases, 0 mismatches
  written_over: 8154 cases, 0 mismatches
test blood_agrees_with_the_reference_on_random_cases ... ok
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 5 filtered out; finished in 0.19s
```

Mutation (see the note below for the change):

```
rc=101
test blood_reproduces_the_vectors ... FAILED
test blood_agrees_with_the_reference_on_random_cases ... FAILED
test result: FAILED. 4 passed; 2 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.67s
  written_over: 1641 cases, 18 mismatches
  written_over: 513 cases, 123 mismatches
123 of 2878 cases differ:
18 of 10000 cases differ:
```

Vulti branch:

```
pin eabe8e011b5953bd74496f5d89c9617f8c4a6a88 tip eabe8e011b5953bd74496f5d89c9617f8c4a6a88 SAME
worktree HEAD eabe8e011b5953bd74496f5d89c9617f8c4a6a88 before:[]
--lib behind: rc=0
test result: ok. 18 passed; 0 failed; 0 ignored; 0 measured; 65 filtered out; finished in 0.01s
after:[]
```

Timings, three runs:

```
behind (waited 0s)
-- run 1 | 19:05  up 12:33, 1 user, load averages: 6.70 10.48 13.70
behind seam, macos aarch64, median and fastest of 101 runs after 5 warm-up
| Run | Implementation | Median | Fastest | Blood / Rust (median) |
|---|---|---:|---:|---:|
| unseen_devices, 8 devices, 10,000 calls | Rust, direct | 2.235 ms | 2.161 ms |  |
| unseen_devices, 8 devices, 10,000 calls | Rust, C seam | 2.412 ms | 2.308 ms |  |
| unseen_devices, 8 devices, 10,000 calls | Blood, C seam | 1.049 ms | 1.005 ms | 0.44x |
| of_devices, 8 devices, 10,000 changes | Rust, direct | 0.036 ms | 0.035 ms |  |
| of_devices, 8 devices, 10,000 changes | Rust, C seam | 0.037 ms | 0.036 ms |  |
| of_devices, 8 devices, 10,000 changes | Blood, C seam | 0.037 ms | 0.037 ms | 1.00x |
| of_entries, 10,000 logins, 8 devices | Rust, direct | 0.730 ms | 0.694 ms |  |
| of_entries, 10,000 logins, 8 devices | Rust, C seam | 0.719 ms | 0.683 ms |  |
| of_entries, 10,000 logins, 8 devices | Blood, C seam | 0.272 ms | 0.268 ms | 0.38x |
-- run 2 | 19:05  up 12:33, 1 user, load averages: 6.70 10.48 13.70
behind seam, macos aarch64, median and fastest of 101 runs after 5 warm-up
| Run | Implementation | Median | Fastest | Blood / Rust (median) |
|---|---|---:|---:|---:|
| unseen_devices, 8 devices, 10,000 calls | Rust, direct | 2.295 ms | 2.177 ms |  |
| unseen_devices, 8 devices, 10,000 calls | Rust, C seam | 2.504 ms | 2.347 ms |  |
| unseen_devices, 8 devices, 10,000 calls | Blood, C seam | 1.103 ms | 1.095 ms | 0.44x |
| of_devices, 8 devices, 10,000 changes | Rust, direct | 0.037 ms | 0.036 ms |  |
| of_devices, 8 devices, 10,000 changes | Rust, C seam | 0.036 ms | 0.035 ms |  |
| of_devices, 8 devices, 10,000 changes | Blood, C seam | 0.037 ms | 0.037 ms | 1.03x |
| of_entries, 10,000 logins, 8 devices | Rust, direct | 0.722 ms | 0.662 ms |  |
| of_entries, 10,000 logins, 8 devices | Rust, C seam | 0.796 ms | 0.723 ms |  |
| of_entries, 10,000 logins, 8 devices | Blood, C seam | 0.315 ms | 0.302 ms | 0.40x |
-- run 3 | 19:05  up 12:33, 1 user, load averages: 6.33 10.34 13.63
behind seam, macos aarch64, median and fastest of 101 runs after 5 warm-up
| Run | Implementation | Median | Fastest | Blood / Rust (median) |
|---|---|---:|---:|---:|
| unseen_devices, 8 devices, 10,000 calls | Rust, direct | 2.185 ms | 2.104 ms |  |
| unseen_devices, 8 devices, 10,000 calls | Rust, C seam | 2.474 ms | 2.324 ms |  |
| unseen_devices, 8 devices, 10,000 calls | Blood, C seam | 1.097 ms | 1.051 ms | 0.44x |
| of_devices, 8 devices, 10,000 changes | Rust, direct | 0.037 ms | 0.036 ms |  |
| of_devices, 8 devices, 10,000 changes | Rust, C seam | 0.037 ms | 0.036 ms |  |
| of_devices, 8 devices, 10,000 changes | Blood, C seam | 0.037 ms | 0.037 ms | 1.01x |
| of_entries, 10,000 logins, 8 devices | Rust, direct | 0.734 ms | 0.695 ms |  |
| of_entries, 10,000 logins, 8 devices | Rust, C seam | 0.732 ms | 0.712 ms |  |
| of_entries, 10,000 logins, 8 devices | Blood, C seam | 0.274 ms | 0.271 ms | 0.37x |
```

Notes: mutation `updated_at > held` to `>=` (behind.blood:71). The reference is a copy of statements of vulti-ffi; `tests/pinned.rs` holds it to the real crate at the pin on 60 sealed vaults.


## picture

Checks, in the repo, then the fresh library (`before` is the file that was there, `after` the rebuilt one):

```
blood check | rc=0 | 0s | ok: check
blood lint | rc=0 | 0s | ok: 0 lint findings
blood test | rc=0 | 1s | ok listed=0 picked=17 executed=13 passed=17 failed=0 skipped=0 refused=0 cached=4
blood test --release | rc=0 | 1s | ok listed=0 picked=17 executed=17 passed=17 failed=0 skipped=0 refused=0
before target/blood/libvb_picture.dylib 451632 9f75eb8ec8a9fb21
before target/blood/vb_picture.h 3728 7b8fd560e6bce366
build rc=0
after  target/blood/libvb_picture.dylib 451632 9f75eb8ec8a9fb21
after  target/blood/vb_picture.h 3728 7b8fd560e6bce366
```

`blood test` again in a copy with no `.blood/` store and `BLOOD_NO_VERDICT_CACHE=1`: `ok listed=0 picked=17 executed=17 passed=17 failed=0 skipped=0 refused=0`

Harness (`VB_REQUIRE_BLOOD=1 cargo test --release -- --nocapture`):

```
test result: ok. 17 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.01s
  fft2: 60 cases, 0 mismatches
test every_plan_length_agrees ... ok
211 cases with odd NaNs in them:
  fft2_part: 15 values NaN on both sides with other bits; 0 other values differ, by at most 0 ulp, 0e0
Blood against the reference, 500 random cases, seed 1 (484 with a result):
  blur: 31 cases, 0 mismatches
  conv_decode: 31 cases, 0 mismatches
  conv_encode: 31 cases, 0 mismatches
  crop: 31 cases, 0 mismatches
  fbm: 31 cases, 0 mismatches
  fft2: 31 cases, 0 mismatches
  fft2_part: 31 cases, 0 mismatches
  from_rgba: 32 cases, 0 mismatches
  noise: 31 cases, 0 mismatches
  par_map: 31 cases, 0 mismatches
  resize: 31 cases, 0 mismatches
  rng: 32 cases, 0 mismatches
  sample: 32 cases, 0 mismatches
  to_rgba: 32 cases, 0 mismatches
  whiten: 31 cases, 0 mismatches
  xcorr: 31 cases, 0 mismatches
test blood_agrees_with_the_reference_on_random_cases ... ok
test result: ok. 3 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.75s
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.06s
test result: ok. 3 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.22s
Blood against 1754 vectors:
  blur: 165 cases, 0 mismatches
  conv_decode: 95 cases, 0 mismatches
  conv_encode: 46 cases, 0 mismatches
  crop: 260 cases, 0 mismatches
  fbm: 73 cases, 0 mismatches
  fft2: 116 cases, 0 mismatches
  fft2_part: 110 cases, 0 mismatches
  from_rgba: 55 cases, 0 mismatches
  noise: 85 cases, 0 mismatches
  par_map: 43 cases, 0 mismatches
  resize: 265 cases, 0 mismatches
  rng: 60 cases, 0 mismatches
  sample: 98 cases, 0 mismatches
  to_rgba: 95 cases, 0 mismatches
  whiten: 123 cases, 0 mismatches
  xcorr: 65 cases, 0 mismatches
test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.22s
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
```

Vectors:

```
vectors rc=0
vectors: identical bytes
git: []
-rw-r--r--@ 1 dev  staff  4457237 Dec 24 17:22 vectors/picture.before.bin
-rw-r--r--@ 1 dev  staff  6771082 Dec 24 18:23 vectors/picture.bin
```

Larger differential:

```
diff picture n=5000 seed=24681357
rc=0 1s
Blood against the reference, 5000 random cases, seed 24681357 (4810 with a result):
  blur: 313 cases, 0 mismatches
  conv_decode: 312 cases, 0 mismatches
  conv_encode: 312 cases, 0 mismatches
  crop: 312 cases, 0 mismatches
  fbm: 313 cases, 0 mismatches
  fft2: 312 cases, 0 mismatches
  fft2_part: 312 cases, 0 mismatches
  from_rgba: 313 cases, 0 mismatches
  noise: 313 cases, 0 mismatches
  par_map: 312 cases, 0 mismatches
  resize: 313 cases, 0 mismatches
  rng: 313 cases, 0 mismatches
  sample: 313 cases, 0 mismatches
  to_rgba: 313 cases, 0 mismatches
  whiten: 312 cases, 0 mismatches
  xcorr: 312 cases, 0 mismatches
test blood_agrees_with_the_reference_on_random_cases ... ok
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 2 filtered out; finished in 0.63s
```

Mutation (see the note below for the change):

```
rc=101
test nans_with_other_bits_stay_nans ... FAILED
test blood_agrees_with_the_reference_on_random_cases ... FAILED
test result: FAILED. 1 passed; 2 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.42s
test the_answers_from_before_stand ... FAILED
test blood_reproduces_the_vectors ... FAILED
test result: FAILED. 3 passed; 2 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.23s
  resize: 265 cases, 80 mismatches
  resize: 31 cases, 13 mismatches
  sample: 32 cases, 17 mismatches
  sample: 98 cases, 28 mismatches
108 of 1754 cases differ:
30 of 500 cases differ:
```

Vulti branch:

```
pin bcfd1b8d1d4250e16a5e9542cff257dbc7de01d1 tip bcfd1b8d1d4250e16a5e9542cff257dbc7de01d1 SAME
worktree HEAD bcfd1b8d1d4250e16a5e9542cff257dbc7de01d1 before:[]
--lib picture: rc=0
test picture::hidden::tests::gallery_dump ... ignored
test picture::hidden::tests::gallery_refusals ... ignored
test picture::hidden::tests::measure ... ignored
test result: ok. 26 passed; 0 failed; 3 ignored; 0 measured; 82 filtered out; finished in 274.87s
after:[]
```

Timings, three runs:

```
picture (waited 0s)
-- run 1 | 19:05  up 12:33, 1 user, load averages: 6.33 10.34 13.63
31 runs each, in turn, after 3 warm-ups; BLOOD_THREADS=unset
| Operation | Rust median | Rust fastest | Blood median | Blood fastest | Blood/Rust median | fastest |
|---|---|---|---|---|---|---|
| blur 2048x2048, sigma 2 | 2.988 ms | 2.757 ms | 2.081 ms | 1.998 ms | 0.70 | 0.72 |
| blur 2048x2048, sigma 12 | 7.783 ms | 7.312 ms | 6.904 ms | 6.442 ms | 0.89 | 0.88 |
| blur 255x255, sigma 12 (1 thread) | 0.757 ms | 0.744 ms | 0.693 ms | 0.682 ms | 0.92 | 0.92 |
| resize 2048x2048 to 1000x1000 | 3.119 ms | 2.951 ms | 3.038 ms | 2.955 ms | 0.97 | 1.00 |
| resize 255x255 to 1024x1024 (1 thread) | 1.705 ms | 1.660 ms | 1.700 ms | 1.660 ms | 1.00 | 1.00 |
| whiten 2048x2048, 3 and 0.7 | 10.619 ms | 10.171 ms | 10.194 ms | 9.822 ms | 0.96 | 0.97 |
| fft2 1024x1024 | 3.745 ms | 3.421 ms | 4.147 ms | 3.810 ms | 1.11 | 1.11 |
| fft2 16384x1 (1 thread) | 0.229 ms | 0.225 ms | 0.212 ms | 0.209 ms | 0.93 | 0.93 |
| xcorr 512x512 | 2.480 ms | 2.266 ms | 2.601 ms | 2.414 ms | 1.05 | 1.07 |
| noise 1024x1024 (1 thread) | 2.114 ms | 2.068 ms | 1.963 ms | 1.928 ms | 0.93 | 0.93 |
| fbm 1024x1024, 5 octaves (1 thread) | 10.321 ms | 10.248 ms | 10.485 ms | 10.391 ms | 1.02 | 1.01 |
| from_rgba 2048x2048 (1 thread) | 2.450 ms | 2.408 ms | 1.715 ms | 1.689 ms | 0.70 | 0.70 |
| to_rgba 2048x2048 (1 thread) | 1.891 ms | 1.855 ms | 2.207 ms | 2.046 ms | 1.17 | 1.10 |
| conv_encode 160 bits (1 thread) | 0.29 us | 0.29 us | 0.29 us | 0.25 us | 1.00 | 0.86 |
| conv_decode 0 bits: the call alone | 0.50 us | 0.46 us | 0.75 us | 0.75 us | 1.50 | 1.64 |
| conv_decode 160 bits (1 thread) | 24.46 us | 24.17 us | 16.88 us | 16.71 us | 0.69 | 0.69 |
| conv_decode 16,000 bits (1 thread) | 6.670 ms | 6.555 ms | 1.615 ms | 1.599 ms | 0.24 | 0.24 |
-- run 2 | 19:05  up 12:33, 1 user, load averages: 6.22 10.25 13.58
31 runs each, in turn, after 3 warm-ups; BLOOD_THREADS=unset
| Operation | Rust median | Rust fastest | Blood median | Blood fastest | Blood/Rust median | fastest |
|---|---|---|---|---|---|---|
| blur 2048x2048, sigma 2 | 3.029 ms | 2.743 ms | 2.155 ms | 2.027 ms | 0.71 | 0.74 |
| blur 2048x2048, sigma 12 | 7.789 ms | 7.401 ms | 6.760 ms | 6.512 ms | 0.87 | 0.88 |
| blur 255x255, sigma 12 (1 thread) | 0.783 ms | 0.740 ms | 0.716 ms | 0.681 ms | 0.91 | 0.92 |
| resize 2048x2048 to 1000x1000 | 3.331 ms | 3.020 ms | 3.160 ms | 2.963 ms | 0.95 | 0.98 |
| resize 255x255 to 1024x1024 (1 thread) | 1.793 ms | 1.670 ms | 1.717 ms | 1.665 ms | 0.96 | 1.00 |
| whiten 2048x2048, 3 and 0.7 | 10.812 ms | 10.340 ms | 10.781 ms | 9.928 ms | 1.00 | 0.96 |
| fft2 1024x1024 | 3.775 ms | 3.288 ms | 4.129 ms | 3.737 ms | 1.09 | 1.14 |
| fft2 16384x1 (1 thread) | 0.249 ms | 0.238 ms | 0.220 ms | 0.213 ms | 0.89 | 0.89 |
| xcorr 512x512 | 2.452 ms | 2.300 ms | 2.656 ms | 2.463 ms | 1.08 | 1.07 |
| noise 1024x1024 (1 thread) | 2.118 ms | 2.078 ms | 1.997 ms | 1.927 ms | 0.94 | 0.93 |
| fbm 1024x1024, 5 octaves (1 thread) | 11.072 ms | 10.302 ms | 11.219 ms | 10.439 ms | 1.01 | 1.01 |
| from_rgba 2048x2048 (1 thread) | 2.421 ms | 2.402 ms | 1.701 ms | 1.689 ms | 0.70 | 0.70 |
| to_rgba 2048x2048 (1 thread) | 1.957 ms | 1.861 ms | 2.245 ms | 2.080 ms | 1.15 | 1.12 |
| conv_encode 160 bits (1 thread) | 0.29 us | 0.25 us | 0.29 us | 0.25 us | 1.00 | 1.00 |
| conv_decode 0 bits: the call alone | 0.50 us | 0.46 us | 0.79 us | 0.75 us | 1.58 | 1.64 |
| conv_decode 160 bits (1 thread) | 25.21 us | 25.12 us | 17.04 us | 17.00 us | 0.68 | 0.68 |
| conv_decode 16,000 bits (1 thread) | 6.914 ms | 6.666 ms | 1.651 ms | 1.609 ms | 0.24 | 0.24 |
-- run 3 | 19:05  up 12:33, 1 user, load averages: 5.88 10.12 13.51
31 runs each, in turn, after 3 warm-ups; BLOOD_THREADS=unset
| Operation | Rust median | Rust fastest | Blood median | Blood fastest | Blood/Rust median | fastest |
|---|---|---|---|---|---|---|
| blur 2048x2048, sigma 2 | 2.910 ms | 2.784 ms | 2.172 ms | 2.004 ms | 0.75 | 0.72 |
| blur 2048x2048, sigma 12 | 7.758 ms | 7.494 ms | 6.914 ms | 6.592 ms | 0.89 | 0.88 |
| blur 255x255, sigma 12 (1 thread) | 0.850 ms | 0.838 ms | 0.770 ms | 0.758 ms | 0.91 | 0.90 |
| resize 2048x2048 to 1000x1000 | 3.221 ms | 3.045 ms | 3.178 ms | 3.046 ms | 0.99 | 1.00 |
| resize 255x255 to 1024x1024 (1 thread) | 1.792 ms | 1.747 ms | 1.772 ms | 1.724 ms | 0.99 | 0.99 |
| whiten 2048x2048, 3 and 0.7 | 11.477 ms | 10.108 ms | 11.359 ms | 10.127 ms | 0.99 | 1.00 |
| fft2 1024x1024 | 3.571 ms | 3.294 ms | 3.991 ms | 3.678 ms | 1.12 | 1.12 |
| fft2 16384x1 (1 thread) | 0.236 ms | 0.229 ms | 0.227 ms | 0.220 ms | 0.96 | 0.96 |
| xcorr 512x512 | 2.591 ms | 2.227 ms | 2.675 ms | 2.391 ms | 1.03 | 1.07 |
| noise 1024x1024 (1 thread) | 2.069 ms | 2.065 ms | 1.921 ms | 1.917 ms | 0.93 | 0.93 |
| fbm 1024x1024, 5 octaves (1 thread) | 10.466 ms | 10.235 ms | 10.632 ms | 10.392 ms | 1.02 | 1.02 |
| from_rgba 2048x2048 (1 thread) | 2.443 ms | 2.400 ms | 1.722 ms | 1.690 ms | 0.70 | 0.70 |
| to_rgba 2048x2048 (1 thread) | 1.902 ms | 1.852 ms | 2.210 ms | 2.043 ms | 1.16 | 1.10 |
| conv_encode 160 bits (1 thread) | 0.29 us | 0.25 us | 0.29 us | 0.25 us | 1.00 | 1.00 |
| conv_decode 0 bits: the call alone | 0.46 us | 0.46 us | 0.75 us | 0.71 us | 1.63 | 1.55 |
| conv_decode 160 bits (1 thread) | 25.33 us | 24.42 us | 16.79 us | 16.71 us | 0.66 | 0.68 |
| conv_decode 16,000 bits (1 thread) | 6.899 ms | 6.642 ms | 1.637 ms | 1.598 ms | 0.24 | 0.24 |
```

Notes: mutation `x0 + 1` to `x0 + 2` (image.blood:99). The larger run was 5,000 cases (they are large; 0.6 s). At `BLOOD_THREADS=1` and `=8`, 1,754 vectors and 2,000 random cases each: 0 mismatches. **One exception to "bit for bit"**: when NaNs with unusual bits go in, 15 values of `fft2_part` come out as NaNs with other bits; the test prints and allows it. The wipe test watches the **Rust reference only**; nothing checks the Blood decoder. Branch: 3 of its tests are `#[ignore]`d and were not run.


## password_import

Checks, in the repo, then the fresh library (`before` is the file that was there, `after` the rebuilt one):

```
blood check | rc=0 | 0s | ok: check
blood lint | rc=0 | 0s | ok: 0 lint findings
blood test | rc=0 | 1s | ok listed=0 picked=18 executed=12 passed=18 failed=0 skipped=0 refused=0 cached=6
blood test --release | rc=0 | 1s | ok listed=0 picked=18 executed=18 passed=18 failed=0 skipped=0 refused=0
before target/blood/libvb_password_import.dylib 267464 b4f5eba38a6028c8
before target/blood/vb_password_import.h 2227 3eb46aff737774f2
build rc=0
after  target/blood/libvb_password_import.dylib 267464 b4f5eba38a6028c8
after  target/blood/vb_password_import.h 2227 3eb46aff737774f2
```

`blood test` again in a copy with no `.blood/` store and `BLOOD_NO_VERDICT_CACHE=1`: `ok listed=0 picked=18 executed=18 passed=18 failed=0 skipped=0 refused=0`

Harness (`VB_REQUIRE_BLOOD=1 cargo test --release -- --nocapture`):

```
Kotlin and Swift on the vectors: 60 of 706 differ
damaged frames: 17279 refused, 121 answered, 0 traps
test malformed_frames_do_not_trap ... ok
Blood on the vectors: 705 cases, 0 mismatches, 0 traps; login pages of 3149 logins as Swift's (1333 have one), 0 cases' not
  import: 705 cases, 0 mismatches
Kotlin and Swift on random cases: 278 of 5000 differ
  username: 37, first in "random 79 dashlane odd damaged"
The Kotlin as it is and as documented: 91 of 5000 differ
Blood on random cases: 5000 cases, 0 mismatches, 0 traps; login pages of 23876 logins as Swift's (10399 have one), 2 cases' not
  import: 5000 cases, 0 mismatches
test result: ok. 7 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 9.84s
```

Vectors:

```
vectors rc=101
vectors: identical bytes
git: []
-rw-r--r--@ 1 dev  staff  3436937 Dec 24 17:13 vectors/password_import.tsv
```

Larger differential:

```
diff password_import n=50000 seed=24681357
rc=101 12s
Kotlin and Swift on random cases: 2923 of 50000 differ
  counts: 46, first in "random 22 web site missing odd"
  host: 359, first in "random 439 1password another ragged odd"
  notes: 655, first in "random 36 chrome another case odd"
  one-time code: 94, first in "random 467 lastpass another ragged odd"
  password: 1401, first in "random 19 keeper odd"
  username: 354, first in "random 251 dashlane case ragged odd"
  whether it is refused: 14, first in "random 236 safari case ragged odd"
The Kotlin as it is and as documented: 1057 of 50000 differ
  counts: 5, first in "random 9018 keeper ragged odd"
  password: 1052, first in "random 19 keeper odd"
7193 of 50000 are refused files
random 12568 web site ragged odd: "Web Site,User Name,Password,Comments\nİ\u{feff}_\u{200d}\u{200d}Σ\n"
  want Plan { duplicates: 0, unusable: 0, repeated: 0, entries: [New { host: "i\u{307}\u{feff}_\u{200d}\u{200d}ς", username: "", password: "", notes: "", quick: true, totp: None }], fresh: [0] }
  got  Some(Plan { duplicates: 0, unusable: 0, repeated: 0, entries: [New { host: "i\u{307}\u{feff}_\u{200d}\u{200d}σ", username: "", password: "", notes: "", quick: true, totp: None }], fresh: [0] })
Blood on random cases: 50000 cases, 1 mismatches, 0 traps; login pages of 242053 logins as Swift's (106391 have one), 25 cases' not
  import: 50000 cases, 1 mismatches
  case 12568 (import): differs at byte 35
    reference: 8200000000000000000000000001000100000000000000 (58 bytes in all)
    got:       8300000000000000000000000001000100000000000000 (58 bytes in all)
thread 'all_three_on_random_cases' (15570388) panicked at harness-kit/src/lib.rs:827:9:
1 of 50000 cases differ:
  import: 50000 cases, 1 mismatches
  case 12568 (import): differs at byte 35
    reference: 8200000000000000000000000001000100000000000000 (58 bytes in all)
    got:       8300000000000000000000000001000100000000000000 (58 bytes in all)
note: run with `RUST_BACKTRACE=1` environment variable to display a backtrace
test all_three_on_random_cases ... FAILED
failures:
failures:
    all_three_on_random_cases
test result: FAILED. 0 passed; 1 failed; 0 ignored; 0 measured; 6 filtered out; finished in 11.55s
error: test failed, to rerun pass `-p vb-password-import --test password_import`
```

Mutation (see the note below for the change):

```
rc=101
test blood_on_the_vectors ... FAILED
test all_three_on_random_cases ... FAILED
test result: FAILED. 5 passed; 2 failed; 0 ignored; 0 measured; 0 filtered out; finished in 3.69s
  import: 5000 cases, 886 mismatches
  import: 705 cases, 121 mismatches
121 of 705 cases differ:
886 of 5000 cases differ:
Blood on random cases: 5000 cases, 886 mismatches, 0 traps; login pages of 14164 logins as Swift's (6113 have one), 1 cases' not
Blood on the vectors: 705 cases, 121 mismatches, 0 traps; login pages of 1952 logins as Swift's (822 have one), 0 cases' not
```

Timings, three runs:

```
password_import (waited 0s)
-- run 1 | 19:06  up 12:33, 1 user, load averages: 5.89 10.05 13.47
5000 logins, 547114 bytes, 500 in the vault; 41 runs after 40 to warm up
| | median | fastest |
|---|---:|---:|
| Kotlin (Java 17) | 17.10 ms | 16.10 ms |
| of it, 5,000 random ids | 11.81 ms | 11.54 ms |
| Swift | 85.09 ms | 80.20 ms |
| of it, 5,000 random ids | 45.68 ms | 42.76 ms |
| Blood, the whole import | 8.04 ms | 7.90 ms |
| Blood, read alone | 1.03 ms | 1.01 ms |
| Blood, ask alone | 0.98 ms | 0.95 ms |
| the caller: framing the vault (32064 bytes) | 0.04 ms | 0.04 ms |
Traps in the timed calls: 0
-- run 2 | 19:06  up 12:33, 1 user, load averages: 5.37 9.80 13.34
5000 logins, 547114 bytes, 500 in the vault; 41 runs after 40 to warm up
| | median | fastest |
|---|---:|---:|
| Kotlin (Java 17) | 15.74 ms | 15.07 ms |
| of it, 5,000 random ids | 10.62 ms | 10.37 ms |
| Swift | 80.78 ms | 79.38 ms |
| of it, 5,000 random ids | 43.83 ms | 42.64 ms |
| Blood, the whole import | 7.88 ms | 7.76 ms |
| Blood, read alone | 1.04 ms | 1.03 ms |
| Blood, ask alone | 0.94 ms | 0.92 ms |
| the caller: framing the vault (32064 bytes) | 0.04 ms | 0.04 ms |
Traps in the timed calls: 0
-- run 3 | 19:06  up 12:33, 1 user, load averages: 5.69 9.67 13.23
5000 logins, 547114 bytes, 500 in the vault; 41 runs after 40 to warm up
| | median | fastest |
|---|---:|---:|
| Kotlin (Java 17) | 15.90 ms | 15.67 ms |
| of it, 5,000 random ids | 11.37 ms | 11.00 ms |
| Swift | 80.56 ms | 79.28 ms |
| of it, 5,000 random ids | 42.51 ms | 41.80 ms |
| Blood, the whole import | 7.75 ms | 7.61 ms |
| Blood, read alone | 1.00 ms | 0.94 ms |
| Blood, ask alone | 0.93 ms | 0.88 ms |
| the caller: framing the vault (32064 bytes) | 0.04 ms | 0.04 ms |
Traps in the timed calls: 0
```

Notes: mutation: a comma inside quotes splits (password_import.blood:157). **The larger run failed**: seed 24681357, case 12568, 1 mismatch of 50,000. Input `Web Site,User Name,Password,Comments\nİ<U+FEFF>_<U+200D><U+200D>Σ\n`: the reference (Java) ends the host in `ς`, Blood in `σ`. Seeds 1, 2, 3 and 4 at 50,000: 0 mismatches each. The list of known differences in DIFFERENCES.md does not name it (format characters round an underscore before a last Σ, after a Latin letter). To repeat: `VB_REQUIRE_BLOOD=1 VB_DIFF_CASES=50000 VB_DIFF_SEED=24681357 cargo test --release -p vb-password-import --test password_import -- --nocapture all_three`. **The vectors binary panics in a clean target directory** ("the crate's cdylib: cargo build first"): after `cargo build --release -p vb-password-import` it reproduces the file byte for byte. Runners: built from nothing by `build-runners.sh` in the new target directory, and once more by hand, exit 0. Three-way: vectors 706 cases, Swift differs from Kotlin on 60, the documented Kotlin from the Kotlin on 16; Blood was compared on 705 (one known difference kept apart). The reference is the Kotlin **with one line changed**, not the app's own. Blood was never compared with Android's ICU lower-casing (DIFFERENCES.md says so).


## list_model

Checks, in the repo, then the fresh library (`before` is the file that was there, `after` the rebuilt one):

```
blood check | rc=0 | 0s | ok: check
blood lint | rc=0 | 0s | ok: 0 lint findings
blood test | rc=0 | 1s | ok listed=0 picked=29 executed=26 passed=29 failed=0 skipped=0 refused=0 cached=3
blood test --release | rc=0 | 1s | ok listed=0 picked=29 executed=29 passed=29 failed=0 skipped=0 refused=0
before target/blood/libvb_list_model.dylib 366819 8624be40dfa3e766
before target/blood/vb_list_model.h 2323 ddcef9ae67b7a12e
build rc=0
after  target/blood/libvb_list_model.dylib 366819 8624be40dfa3e766
after  target/blood/vb_list_model.h 2323 ddcef9ae67b7a12e
```

`blood test` again in a copy with no `.blood/` store and `BLOOD_NO_VERDICT_CACHE=1`: `ok listed=0 picked=29 executed=29 passed=29 failed=0 skipped=0 refused=0`

Harness (`VB_REQUIRE_BLOOD=1 cargo test --release -- --nocapture`):

```
  files: 141 cases, 0 mismatches
  site: 50 cases, 0 mismatches
  text: 53 cases, 0 mismatches
  used: 63 cases, 0 mismatches
  view: 413 cases, 0 mismatches
blood / Kotlin, vectors: 699 cases, 26 differ
blood / Swift, vectors: 720 cases, 167 differ
  files: 860 cases, 0 mismatches
  site: 391 cases, 0 mismatches
  text: 398 cases, 0 mismatches
  used: 418 cases, 0 mismatches
  view: 2933 cases, 0 mismatches
  files: 10 cases, 0 mismatches
  site: 6 cases, 0 mismatches
  text: 5 cases, 0 mismatches
  used: 5 cases, 0 mismatches
  view: 34 cases, 0 mismatches
Kotlin / rule: 4877 cases, 174 differ
Swift / rule: 5000 cases, 1026 differ
Kotlin runner / vectors: 720 of 720 the same
Swift runner / vectors: 720 of 720 the same
test result: ok. 6 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.73s
```

Vectors:

```
vectors rc=0
vectors: identical bytes
git: []
-rw-r--r--@ 1 dev  staff  1826078 Dec 24 18:24 vectors/list_model.bin
```

Larger differential:

```
diff list_model n=50000 seed=24681357
rc=0 2s
blood / rule, random
  files: 8390 cases, 0 mismatches
  site: 4166 cases, 0 mismatches
  text: 4211 cases, 0 mismatches
  used: 4106 cases, 0 mismatches
  view: 29127 cases, 0 mismatches
test blood_matches_the_rule_on_random_cases ... ok
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 5 filtered out; finished in 1.46s
```

Mutation (see the note below for the change):

```
rc=101
test blood_matches_the_rule_on_random_cases ... FAILED
test result: FAILED. 5 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out; finished in 2.35s
  view: 2933 cases, 1 mismatches
1 of 5000 cases differ:
```

Timings, three runs:

```
list_model (waited 0s)
-- run 1 | 19:06  up 12:34, 1 user, load averages: 5.04 9.40 13.10
5,000 entries, 40 runs after 40 of warm-up; median (fastest), ms
                                     rows             Kotlin              Swift              Blood
mixed: search "site" + Name          1997 3.880 ms (3.576 ms) 14.079 ms (12.988 ms) 1.060 ms (0.967 ms)
mixed: search "zz" (few) + Name         0 3.591 ms (3.195 ms) 7.102 ms (6.450 ms) 0.831 ms (0.775 ms)
mixed: Name, sections                4658 92.262 ms (76.316 ms) 20.720 ms (19.319 ms) 1.581 ms (1.414 ms)
mixed: Newest                        4658 43.559 ms (36.525 ms) 4.416 ms (4.021 ms) 1.204 ms (1.134 ms)
mixed: Label                         4658 89.122 ms (73.443 ms) 6.819 ms (6.409 ms) 1.691 ms (1.431 ms)
mixed: Username                      4658 97.094 ms (90.070 ms) 17.197 ms (15.669 ms) 1.740 ms (1.632 ms)
logins: search "site" + Name         3332 2.505 ms (2.208 ms) 17.676 ms (16.479 ms) 1.237 ms (1.181 ms)
logins: search "zz" (few) + Name        0 0.456 ms (0.431 ms) 7.990 ms (7.196 ms) 0.830 ms (0.794 ms)
logins: Name, sections               4426 4.592 ms (4.313 ms) 19.606 ms (17.987 ms) 1.577 ms (1.456 ms)
logins: Newest                       4426 2.017 ms (1.784 ms) 4.703 ms (4.208 ms) 1.219 ms (1.142 ms)
logins: Label                        4426 3.934 ms (3.583 ms) 7.461 ms (6.870 ms) 1.563 ms (1.483 ms)
logins: Username                     4426 2.270 ms (2.077 ms) 18.226 ms (16.367 ms) 2.091 ms (1.849 ms)
mixed: only reading the vault                              -                  - 0.568 ms (0.551 ms)
an empty vault, one title                                  -                  - 0.000 ms (0.000 ms)
-- run 2 | 19:07  up 12:34, 1 user, load averages: 6.49 9.14 12.80
5,000 entries, 40 runs after 40 of warm-up; median (fastest), ms
                                     rows             Kotlin              Swift              Blood
mixed: search "site" + Name          1997 4.736 ms (4.227 ms) 13.359 ms (12.028 ms) 0.938 ms (0.909 ms)
mixed: search "zz" (few) + Name         0 4.765 ms (4.149 ms) 6.420 ms (6.156 ms) 0.766 ms (0.751 ms)
mixed: Name, sections                4658 91.635 ms (82.462 ms) 19.206 ms (17.595 ms) 1.455 ms (1.363 ms)
mixed: Newest                        4658 50.827 ms (44.747 ms) 3.848 ms (3.636 ms) 1.195 ms (1.097 ms)
mixed: Label                         4658 90.273 ms (73.247 ms) 5.876 ms (5.778 ms) 1.515 ms (1.450 ms)
mixed: Username                      4658 78.357 ms (70.369 ms) 16.939 ms (15.672 ms) 1.713 ms (1.572 ms)
logins: search "site" + Name         3332 2.767 ms (2.204 ms) 16.808 ms (15.213 ms) 1.161 ms (1.081 ms)
logins: search "zz" (few) + Name        0 0.922 ms (0.430 ms) 6.979 ms (6.531 ms) 0.702 ms (0.691 ms)
logins: Name, sections               4426 4.318 ms (3.960 ms) 17.632 ms (16.455 ms) 1.366 ms (1.318 ms)
logins: Newest                       4426 1.736 ms (1.586 ms) 4.197 ms (3.901 ms) 1.073 ms (1.036 ms)
logins: Label                        4426 3.302 ms (3.206 ms) 6.681 ms (6.171 ms) 1.392 ms (1.355 ms)
logins: Username                     4426 2.005 ms (1.854 ms) 15.834 ms (15.060 ms) 1.739 ms (1.694 ms)
mixed: only reading the vault                              -                  - 0.514 ms (0.506 ms)
an empty vault, one title                                  -                  - 0.000 ms (0.000 ms)
-- run 3 | 19:08  up 12:35, 1 user, load averages: 7.80 9.18 12.62
5,000 entries, 40 runs after 40 of warm-up; median (fastest), ms
                                     rows             Kotlin              Swift              Blood
mixed: search "site" + Name          1997 4.177 ms (3.773 ms) 12.347 ms (11.763 ms) 0.886 ms (0.882 ms)
mixed: search "zz" (few) + Name         0 4.439 ms (3.692 ms) 6.306 ms (5.987 ms) 0.714 ms (0.709 ms)
mixed: Name, sections                4658 89.323 ms (76.822 ms) 19.463 ms (17.686 ms) 1.305 ms (1.289 ms)
mixed: Newest                        4658 43.337 ms (37.998 ms) 3.940 ms (3.802 ms) 1.045 ms (1.040 ms)
mixed: Label                         4658 73.424 ms (67.681 ms) 5.829 ms (5.694 ms) 1.426 ms (1.376 ms)
mixed: Username                      4658 79.737 ms (74.130 ms) 16.512 ms (15.531 ms) 1.494 ms (1.480 ms)
logins: search "site" + Name         3332 1.767 ms (1.595 ms) 17.160 ms (15.726 ms) 1.073 ms (1.066 ms)
logins: search "zz" (few) + Name        0 0.424 ms (0.412 ms) 6.988 ms (6.664 ms) 0.689 ms (0.687 ms)
logins: Name, sections               4426 3.269 ms (3.160 ms) 17.611 ms (16.089 ms) 1.315 ms (1.290 ms)
logins: Newest                       4426 1.230 ms (1.197 ms) 4.031 ms (3.958 ms) 1.020 ms (1.004 ms)
logins: Label                        4426 2.785 ms (2.723 ms) 6.356 ms (6.093 ms) 1.371 ms (1.339 ms)
logins: Username                     4426 1.543 ms (1.487 ms) 15.740 ms (14.368 ms) 1.672 ms (1.651 ms)
mixed: only reading the vault                              -                  - 0.503 ms (0.499 ms)
an empty vault, one title                                  -                  - 0.000 ms (0.000 ms)
```

Notes: mutation `len() < 4` to `<= 4` (list_model.blood:161): caught by 1 of 5,000 random cases, by **no vector**. The app runners in `target/m-list_model/refs` were an earlier build; built from nothing in a copy, with the core from the pin, they gave the same counts and the same vectors file.


## harness-kit

`cargo test --release -p vb-kit`: exit 101. `tests/kit.rs`: 9 passed.
`tests/lib.rs`: `loads_calls_and_sees_traps` FAILED. See claim 1.

## bindgen

`bindgen/run-tests.sh`: exit 0.

```
swift: 6310 checks, 0 failed
swift: 6310 checks, 0 failed
swift: 6309 checks, 0 failed
kotlin: 6309 checks, 0 failed
kotlin: 6309 checks, 0 failed
kotlin: 6309 checks, 0 failed
```

Some vector cases cannot be written in the generated types; the script says so
and does not check them. The Android build did not run (`ANDROID_NDK_HOME` is
not set).

## scripts/loc.sh

Exit 0. Output:

```
Pin: `f4d743baa0a32152b3b5b44be741cd1b16d13138` (2026-12-24, Use history: a record whose start could not be read gets one again at its next use)

## vulti-core/src by tier

| Module | Lines | Code | In-file tests | Blood code |
|---|---:|---:|---:|---:|
| **Tier 1: plain logic, no crypto library** | | | | |
| `idscan` | 1308 | 1022 | 286 | 1771 |
| `item` | 834 | 566 | 268 | 1155 |
| `usage` | 684 | 320 | 364 | 494 |
| `code_import` | 643 | 611 | 32 | 1605 |
| `login_page` | 412 | 208 | 204 | 739 |
| `merge` | 258 | 258 | 0 | 1409 |
| `csv` | 234 | 106 | 128 | 891 |
| `error` | 75 | 75 | 0 | 0 |
| *Subtotal* | *4448* | *3166* | *1282* | *8064* |
| **Tier 1b: the picture key's signal processing** | | | | |
| `picture/hidden/gallery` | 1829 | 1829 | 0 |  |
| `picture/hidden/read` | 977 | 977 | 0 |  |
| `picture/hidden/tests` | 472 | 0 | 472 |  |
| `picture/hidden/attack` | 320 | 320 | 0 |  |
| `picture/hidden/fft` | 277 | 173 | 104 |  |
| `picture/hidden/mod` | 259 | 259 | 0 |  |
| `picture/hidden/image` | 228 | 228 | 0 |  |
| `picture/hidden/embed` | 214 | 214 | 0 |  |
| `picture/hidden/conv` | 91 | 63 | 28 |  |
| `picture/hidden/par` | 62 | 62 | 0 |  |
| `picture/mod` | 41 | 41 | 0 |  |
| *Subtotal* | *4770* | *4166* | *604* | *678* |
| **Tier 2: needs only hashes or randomness** | | | | |
| `health` | 847 | 613 | 234 | 4166 |
| `totp` | 555 | 409 | 146 | 748 |
| `genpass` | 339 | 211 | 128 | 2323 |
| *Subtotal* | *1741* | *1233* | *508* | *7237* |
| **Tier 3: storage and protocol built on crypto calls** | | | | |
| `sync` | 1793 | 1793 | 0 | 0 |
| `quick` | 1166 | 1166 | 0 | 0 |
| `activity` | 838 | 838 | 0 | 0 |
| `passkey` | 627 | 456 | 171 | 0 |
| `ssh` | 613 | 421 | 192 | 0 |
| `backup` | 323 | 323 | 0 | 0 |
| `vaults` | 231 | 231 | 0 | 0 |
| `device` | 159 | 159 | 0 | 0 |
| `share` | 153 | 153 | 0 | 0 |
| `blob` | 130 | 130 | 0 | 0 |
| *Subtotal* | *6033* | *5670* | *363* | *0* |
| **Tier 4: the cryptography itself** | | | | |
| `vault` | 932 | 932 | 0 | 0 |
| `emergency` | 759 | 725 | 34 | 0 |
| `pairing` | 747 | 747 | 0 | 0 |
| `sharing` | 463 | 463 | 0 | 0 |
| `frost` | 325 | 325 | 0 | 0 |
| `cosign` | 287 | 287 | 0 | 0 |
| `group` | 235 | 235 | 0 | 0 |
| `seal3` | 230 | 230 | 0 | 0 |
| `vault3` | 207 | 207 | 0 | 0 |
| `pq_share` | 156 | 129 | 27 | 0 |
| `unlock` | 124 | 124 | 0 | 0 |
| `pq_identity` | 121 | 121 | 0 | 0 |
| `seal` | 118 | 118 | 0 | 0 |
| `rng` | 31 | 31 | 0 | 0 |
| *Subtotal* | *4735* | *4674* | *61* | *0* |
| **Other: the crate root** | | | | |
| `lib` | 70 | 70 | 0 | 0 |
| *Subtotal* | *70* | *70* | *0* | *0* |
| **Total (Rust files)** | **21797** | **18979** | **2818** | **15979** |

Data files in `src`, not counted above:

- `words/bip39-english.txt`: 2048 lines

## Ported modules: Blood beside Rust

| Module | Rust code | Blood code | Blood / Rust | Rust tests | Blood tests | Rust glue | Blood glue |
|---|---:|---:|---:|---:|---:|---:|---:|
| `behind` | 0 | 407 | n/a | 0 | 217 | 93 | 229 |
| `code_import` | 611 | 1605 | 2.63 | 32 | 554 | 93 | 196 |
| `csv` | 106 | 891 | 8.41 | 128 | 332 | 93 | 116 |
| `genpass` | 211 | 2323 | 11.01 | 128 | 230 | 93 | 92 |
| `health` | 613 | 4166 | 6.80 | 234 | 473 | 93 | 159 |
| `idscan` | 1022 | 1771 | 1.73 | 286 | 511 | 93 | 91 |
| `item` | 566 | 1155 | 2.04 | 268 | 333 | 93 | 200 |
| `list_model` | 0 | 814 | n/a | 0 | 515 | 93 | 315 |
| `login_page` | 208 | 739 | 3.55 | 204 | 383 | 93 | 75 |
| `merge` | 258 | 1409 | 5.46 | 0 | 474 | 93 | 140 |
| `password_import` | 0 | 624 | n/a | 0 | 263 | 93 | 168 |
| `picture_gallery` | 0 | 2686 | n/a | 0 | 204 | 93 | 284 |
| `picture_key` | 0 | 3880 | n/a | 0 | 194 | 93 | 653 |
| `picture` | 4166 | 678 | 0.16 | 604 | 326 | 93 | 290 |
| `totp` | 409 | 748 | 1.83 | 146 | 452 | 93 | 120 |
| `ui_scout` | 0 | 161 | n/a | 0 | 0 | 93 | 0 |
| `usage` | 320 | 494 | 1.54 | 364 | 337 | 313 | 165 |

Rust glue: `harness/src/<module>.rs` and the exports of `harness/src/seam_c.rs`. Rust tests: the module's in-file tests only (its cases in `vulti-core/tests` and the vectors are shared by both sides).

| Blood file | Lines | Code | Tests | Glue |
|---|---:|---:|---:|---:|
| `blood/behind/behind.blood` | 250 | 250 | 0 | 0 |
| `blood/behind/behind_tests.blood` | 172 | 0 | 172 | 0 |
| `blood/behind/lib.blood` | 157 | 157 | 0 | 0 |
| `blood/behind/lib_tests.blood` | 45 | 0 | 45 | 0 |
| `blood/behind/seam.blood` | 229 | 0 | 0 | 229 |
| `blood/code_import/casing.blood` | 91 | 91 | 0 | 0 |
| `blood/code_import/code_import.blood` | 1061 | 1061 | 0 | 0 |
| `blood/code_import/code_import_tests.blood` | 263 | 0 | 263 | 0 |
| `blood/code_import/error.blood` | 12 | 12 | 0 | 0 |
| `blood/code_import/fixtures_tests.blood` | 97 | 0 | 97 | 0 |
| `blood/code_import/fuzz_tests.blood` | 194 | 0 | 194 | 0 |
| `blood/code_import/json.blood` | 183 | 183 | 0 | 0 |
| `blood/code_import/seam.blood` | 196 | 0 | 0 | 196 |
| `blood/code_import/text.blood` | 152 | 152 | 0 | 0 |
| `blood/code_import/totp.blood` | 33 | 33 | 0 | 0 |
| `blood/code_import/vault.blood` | 73 | 73 | 0 | 0 |
| `blood/csv/csv.blood` | 254 | 254 | 0 | 0 |
| `blood/csv/csv_tests.blood` | 282 | 0 | 282 | 0 |
| `blood/csv/entry.blood` | 390 | 390 | 0 | 0 |
| `blood/csv/login_page.blood` | 213 | 213 | 0 | 0 |
| `blood/csv/login_page_tests.blood` | 50 | 0 | 50 | 0 |
| `blood/csv/quick.blood` | 34 | 34 | 0 | 0 |
| `blood/csv/seam.blood` | 116 | 0 | 0 | 116 |
| `blood/genpass/bip39_english.blood` | 2054 | 2054 | 0 | 0 |
| `blood/genpass/genpass.blood` | 241 | 241 | 0 | 0 |
| `blood/genpass/genpass_tests.blood` | 230 | 0 | 230 | 0 |
| `blood/genpass/rng.blood` | 28 | 28 | 0 | 0 |
| `blood/genpass/seam.blood` | 92 | 0 | 0 | 92 |
| `blood/health/common.blood` | 628 | 628 | 0 | 0 |
| `blood/health/genpass.blood` | 106 | 106 | 0 | 0 |
| `blood/health/health.blood` | 941 | 941 | 0 | 0 |
| `blood/health/health_tests.blood` | 424 | 0 | 424 | 0 |
| `blood/health/helpers_tests.blood` | 49 | 0 | 49 | 0 |
| `blood/health/seam.blood` | 159 | 0 | 0 | 159 |
| `blood/health/shape.blood` | 154 | 154 | 0 | 0 |
| `blood/health/text.blood` | 20 | 20 | 0 | 0 |
| `blood/health/usage.blood` | 128 | 128 | 0 | 0 |
| `blood/health/vault.blood` | 137 | 137 | 0 | 0 |
| `blood/health/words.blood` | 2052 | 2052 | 0 | 0 |
| `blood/idscan/casing.blood` | 201 | 201 | 0 | 0 |
| `blood/idscan/idscan.blood` | 1328 | 1328 | 0 | 0 |
| `blood/idscan/idscan_tests.blood` | 454 | 0 | 454 | 0 |
| `blood/idscan/item.blood` | 66 | 66 | 0 | 0 |
| `blood/idscan/item_tests.blood` | 23 | 0 | 23 | 0 |
| `blood/idscan/seam.blood` | 91 | 0 | 0 | 91 |
| `blood/idscan/text.blood` | 176 | 176 | 0 | 0 |
| `blood/idscan/text_tests.blood` | 34 | 0 | 34 | 0 |
| `blood/item/casing.blood` | 98 | 98 | 0 | 0 |
| `blood/item/item.blood` | 614 | 614 | 0 | 0 |
| `blood/item/item_tests.blood` | 333 | 0 | 333 | 0 |
| `blood/item/json.blood` | 279 | 279 | 0 | 0 |
| `blood/item/seam.blood` | 200 | 0 | 0 | 200 |
| `blood/item/text.blood` | 164 | 164 | 0 | 0 |
| `blood/list_model/file_tree.blood` | 177 | 177 | 0 | 0 |
| `blood/list_model/file_tree_tests.blood` | 104 | 0 | 104 | 0 |
| `blood/list_model/list_model.blood` | 540 | 540 | 0 | 0 |
| `blood/list_model/list_model_tests.blood` | 411 | 0 | 411 | 0 |
| `blood/list_model/seam.blood` | 315 | 0 | 0 | 315 |
| `blood/list_model/text.blood` | 97 | 97 | 0 | 0 |
| `blood/login_page/health_url.blood` | 21 | 21 | 0 | 0 |
| `blood/login_page/helpers_tests.blood` | 37 | 0 | 37 | 0 |
| `blood/login_page/login_page.blood` | 538 | 538 | 0 | 0 |
| `blood/login_page/login_page_tests.blood` | 346 | 0 | 346 | 0 |
| `blood/login_page/quick_host.blood` | 138 | 138 | 0 | 0 |
| `blood/login_page/seam.blood` | 75 | 0 | 0 | 75 |
| `blood/login_page/text.blood` | 42 | 42 | 0 | 0 |
| `blood/merge/activity.blood` | 23 | 23 | 0 | 0 |
| `blood/merge/entry.blood` | 643 | 643 | 0 | 0 |
| `blood/merge/entry_tests.blood` | 57 | 0 | 57 | 0 |
| `blood/merge/merge.blood` | 505 | 505 | 0 | 0 |
| `blood/merge/merge_tests.blood` | 380 | 0 | 380 | 0 |
| `blood/merge/quick.blood` | 238 | 238 | 0 | 0 |
| `blood/merge/quick_tests.blood` | 37 | 0 | 37 | 0 |
| `blood/merge/seam.blood` | 140 | 0 | 0 | 140 |
| `blood/password_import/password_import.blood` | 444 | 444 | 0 | 0 |
| `blood/password_import/password_import_tests.blood` | 223 | 0 | 223 | 0 |
| `blood/password_import/seam.blood` | 168 | 0 | 0 | 168 |
| `blood/password_import/text.blood` | 180 | 180 | 0 | 0 |
| `blood/password_import/text_tests.blood` | 40 | 0 | 40 | 0 |
| `blood/picture_gallery/attack.blood` | 345 | 345 | 0 | 0 |
| `blood/picture_gallery/attack_tests.blood` | 99 | 0 | 99 | 0 |
| `blood/picture_gallery/base/image.blood` | 303 | 303 | 0 | 0 |
| `blood/picture_gallery/base/libm.blood` | 15 | 15 | 0 | 0 |
| `blood/picture_gallery/base/par.blood` | 55 | 55 | 0 | 0 |
| `blood/picture_gallery/base/rng.blood` | 40 | 40 | 0 | 0 |
| `blood/picture_gallery/gallery.blood` | 1911 | 1911 | 0 | 0 |
| `blood/picture_gallery/gallery_tests.blood` | 105 | 0 | 105 | 0 |
| `blood/picture_gallery/libmf.blood` | 17 | 17 | 0 | 0 |
| `blood/picture_gallery/seam.blood` | 284 | 0 | 0 | 284 |
| `blood/picture_key/base/conv.blood` | 65 | 65 | 0 | 0 |
| `blood/picture_key/base/fft.blood` | 155 | 155 | 0 | 0 |
| `blood/picture_key/base/image.blood` | 240 | 240 | 0 | 0 |
| `blood/picture_key/base/libm.blood` | 15 | 15 | 0 | 0 |
| `blood/picture_key/base/par.blood` | 30 | 30 | 0 | 0 |
| `blood/picture_key/base/rng.blood` | 38 | 38 | 0 | 0 |
| `blood/picture_key/embed.blood` | 177 | 177 | 0 | 0 |
| `blood/picture_key/gallery/attack.blood` | 328 | 328 | 0 | 0 |
| `blood/picture_key/gallery/gallery.blood` | 1617 | 1617 | 0 | 0 |
| `blood/picture_key/gallery/libmf.blood` | 47 | 47 | 0 | 0 |
| `blood/picture_key/mod.blood` | 230 | 230 | 0 | 0 |
| `blood/picture_key/mod_tests.blood` | 146 | 0 | 146 | 0 |
| `blood/picture_key/read.blood` | 938 | 938 | 0 | 0 |
| `blood/picture_key/read_tests.blood` | 48 | 0 | 48 | 0 |
| `blood/picture_key/seam.blood` | 653 | 0 | 0 | 653 |
| `blood/picture/conv.blood` | 86 | 86 | 0 | 0 |
| `blood/picture/conv_tests.blood` | 25 | 0 | 25 | 0 |
| `blood/picture/fft.blood` | 179 | 179 | 0 | 0 |
| `blood/picture/fft_tests.blood` | 123 | 0 | 123 | 0 |
| `blood/picture/image.blood` | 303 | 303 | 0 | 0 |
| `blood/picture/image_tests.blood` | 130 | 0 | 130 | 0 |
| `blood/picture/libm.blood` | 15 | 15 | 0 | 0 |
| `blood/picture/par.blood` | 55 | 55 | 0 | 0 |
| `blood/picture/par_tests.blood` | 37 | 0 | 37 | 0 |
| `blood/picture/rng.blood` | 40 | 40 | 0 | 0 |
| `blood/picture/rng_tests.blood` | 11 | 0 | 11 | 0 |
| `blood/picture/seam.blood` | 265 | 0 | 0 | 265 |
| `blood/picture/tools/tasks-forward.blood` | 25 | 0 | 0 | 25 |
| `blood/totp/crypto_tests.blood` | 72 | 0 | 72 | 0 |
| `blood/totp/error.blood` | 14 | 14 | 0 | 0 |
| `blood/totp/seam.blood` | 120 | 0 | 0 | 120 |
| `blood/totp/text.blood` | 37 | 37 | 0 | 0 |
| `blood/totp/text_tests.blood` | 20 | 0 | 20 | 0 |
| `blood/totp/totp.blood` | 490 | 490 | 0 | 0 |
| `blood/totp/totp_json.blood` | 207 | 207 | 0 | 0 |
| `blood/totp/totp_json_tests.blood` | 73 | 0 | 73 | 0 |
| `blood/totp/totp_tests.blood` | 287 | 0 | 287 | 0 |
| `blood/ui_scout/imports/main.blood` | 12 | 12 | 0 | 0 |
| `blood/ui_scout/rust_core/main.blood` | 19 | 19 | 0 | 0 |
| `blood/ui_scout/ui_probe/probes.blood` | 130 | 130 | 0 | 0 |
| `blood/usage/seam.blood` | 128 | 0 | 0 | 128 |
| `blood/usage/tools/checker-false-refusal.blood` | 37 | 0 | 0 | 37 |
| `blood/usage/usage.blood` | 494 | 494 | 0 | 0 |
| `blood/usage/usage_tests.blood` | 337 | 0 | 337 | 0 |

## The rest of the workspace

| Part | Files | Lines | Code | Tests |
|---|---:|---:|---:|---:|
| `vulti-core/tests` | 31 | 11368 | 0 | 11368 |
| `vulti-ffi/src` | 10 | 11664 | 7981 | 3683 |
| `vulti-ffi/tests` | 1 | 475 | 0 | 475 |
| `vulti-net` | 4 | 704 | 704 | 0 |
| `vulti-relay` | 1 | 474 | 337 | 137 |
| `vulti-host` | 1 | 226 | 226 | 0 |
```

- The commit it reads is the pin of `harness/Cargo.toml`, `f4d743b`
  (harden-usage), so for every module but usage and those with no Rust side the
  Rust is the code **before** hardening. Hardened Rust, code lines counted
  here: idscan 1220, item 728, code_import 1236, login_page 445, merge 412,
  csv 268, health 887, totp 562, genpass 256, behind 262.
- Inflated by data: genpass (`bip39_english.blood`, 2054 of its lines), health
  (`words.blood` 2052, `common.blood` 628).
- Copies of other modules counted as code: health (genpass, usage, vault), csv
  (entry, login_page, quick), merge (entry, quick, activity), login_page
  (quick_host, health_url), code_import (totp, vault), idscan (item).
- picture's 0.16 means nothing: its Rust side is all of `picture/`.
- behind, password_import and list_model show no Rust.
- "Rust glue" is `harness/`'s for every module but usage.

## scripts/sizes.sh

Exit 0. Output:

```
| Library | CPU | Bytes | Stripped | Built from |
|---|---|---:|---:|---|
| `VultiFFI.xcframework/ios-arm64-simulator/libvulti_ffi.a` | arm64 | 74621312 | 17565768 | unknown build (2026-12-24 15:37) |
| `VultiFFI.xcframework/ios-arm64/libvulti_ffi.a` | arm64 | 74637368 | 17576616 | unknown build (2026-12-24 15:36) |
| `VultiFFI.xcframework/macos-arm64_x86_64/libvulti_ffi.a` | x86_64 arm64 | 151147008 | 36479608 | unknown build (2026-12-24 15:38) |
| `VultiFFI.xcframework/watchos-arm64_arm64_32/libvulti_ffi.a` | arm64 arm64_32 | 139255048 | 35453144 | unknown build (2026-12-24 15:38) |
| `VultiFFI.xcframework/watchos-arm64-simulator/libvulti_ffi.a` | arm64 | 74559320 | 17557792 | unknown build (2026-12-24 15:38) |
| `jniLibs/arm64-v8a/libtailcat.so` | ARM aarch64 64-bit | 17235728 | n/a | unknown build (2026-12-24 15:43) |
| `jniLibs/arm64-v8a/libvulti_ffi.so` | ARM aarch64 64-bit | 8614048 | n/a | unknown build (2026-12-24 15:39) |
| `jniLibs/arm64-v8a/libvulti_net.so` | ARM aarch64 64-bit | 8531016 | n/a | unknown build (2026-12-24 15:43) |
| `jniLibs/armeabi-v7a/libtailcat.so` | ARM 32-bit | 16429184 | n/a | unknown build (2026-12-24 15:43) |
| `jniLibs/armeabi-v7a/libvulti_ffi.so` | ARM 32-bit | 6572876 | n/a | unknown build (2026-12-24 15:39) |
| `jniLibs/armeabi-v7a/libvulti_net.so` | ARM 32-bit | 5456536 | n/a | unknown build (2026-12-24 15:43) |
| `jniLibs/x86_64/libtailcat.so` | x86-64 64-bit | 18470224 | n/a | unknown build (2026-12-24 15:43) |
| `jniLibs/x86_64/libvulti_ffi.so` | x86-64 64-bit | 9408152 | n/a | unknown build (2026-12-24 15:40) |
| `jniLibs/x86_64/libvulti_net.so` | x86-64 64-bit | 9478040 | n/a | unknown build (2026-12-24 15:43) |
| `libvb_harness.dylib` (Rust reference behind the seam) | arm64 | 643568 | 501120 | pin `f4d743baa0a3`, vulti-blood at cfac68c, uncommitted changes (2026-12-24 16:10) |
| `libvb_behind.dylib` (Blood, behind the seam) | arm64 | 383295 | 383327 | Blood blood 0.0.22 (#609f4152, store vintage #97d9c993), vulti-blood at cfac68c, uncommitted changes (2026-12-24 18:16) |
| `libvb_code_import.dylib` (Blood, behind the seam) | arm64 | 465844 | 465876 | Blood blood 0.0.22 (#609f4152, store vintage #97d9c993), vulti-blood at cfac68c, uncommitted changes (2026-12-24 18:16) |
| `libvb_csv.dylib` (Blood, behind the seam) | arm64 | 399580 | 399612 | Blood blood 0.0.22 (#609f4152, store vintage #97d9c993), vulti-blood at cfac68c, uncommitted changes (2026-12-24 18:15) |
| `libvb_genpass.dylib` (Blood, behind the seam) | arm64 | 201552 | 201584 | Blood blood 0.0.22 (#609f4152, store vintage #97d9c993), vulti-blood at cfac68c, uncommitted changes (2026-12-24 18:15) |
| `libvb_health.dylib` (Blood, behind the seam) | arm64 | 581839 | 581871 | Blood blood 0.0.22 (#609f4152, store vintage #97d9c993), vulti-blood at cfac68c, uncommitted changes (2026-12-24 18:16) |
| `libvb_idscan.dylib` (Blood, behind the seam) | arm64 | 333567 | 333599 | Blood blood 0.0.22 (#609f4152, store vintage #97d9c993), vulti-blood at cfac68c, uncommitted changes (2026-12-24 18:15) |
| `libvb_item.dylib` (Blood, behind the seam) | arm64 | 317725 | 317757 | Blood blood 0.0.22 (#609f4152, store vintage #97d9c993), vulti-blood at cfac68c, uncommitted changes (2026-12-24 18:15) |
| `libvb_list_model.dylib` (Blood, behind the seam) | arm64 | 366819 | 366851 | Blood blood 0.0.22 (#609f4152, store vintage #97d9c993), vulti-blood at cfac68c, uncommitted changes (2026-12-24 18:16) |
| `libvb_login_page.dylib` (Blood, behind the seam) | arm64 | 201331 | 201363 | Blood blood 0.0.22 (#609f4152, store vintage #97d9c993), vulti-blood at cfac68c, uncommitted changes (2026-12-24 18:15) |
| `libvb_merge.dylib` (Blood, behind the seam) | arm64 | 515614 | 515646 | Blood blood 0.0.22 (#609f4152, store vintage #97d9c993), vulti-blood at cfac68c, uncommitted changes (2026-12-24 18:15) |
| `libvb_password_import.dylib` (Blood, behind the seam) | arm64 | 267464 | 267496 | Blood blood 0.0.22 (#609f4152, store vintage #97d9c993), vulti-blood at cfac68c, uncommitted changes (2026-12-24 18:16) |
| `libvb_picture_gallery.dylib` (Blood, behind the seam) | arm64 | 617336 | 617368 | Blood blood 0.0.22 (#609f4152, store vintage #97d9c993), vulti-blood at cfac68c, uncommitted changes (2026-12-24 18:10) |
| `libvb_picture_key.dylib` (Blood, behind the seam) | arm64 | 650820 | 650852 | Blood blood 0.0.22 (#609f4152, store vintage #97d9c993), vulti-blood at cfac68c, uncommitted changes (2026-12-24 17:47) |
| `libvb_picture.dylib` (Blood, behind the seam) | arm64 | 451632 | 451664 | Blood blood 0.0.22 (#609f4152, store vintage #97d9c993), vulti-blood at cfac68c, uncommitted changes (2026-12-24 18:16) |
| `libvb_totp.dylib` (Blood, behind the seam) | arm64 | 466013 | 466061 | Blood blood 0.0.22 (#609f4152, store vintage #97d9c993), vulti-blood at cfac68c, uncommitted changes (2026-12-24 18:15) |
| `libvb_usage.dylib` (Blood, behind the seam) | arm64 | 416110 | 416142 | Blood blood 0.0.22 (#609f4152, store vintage #97d9c993), vulti-blood at cfac68c, uncommitted changes (2026-12-24 18:15) |

No llvm-strip on this machine: the Android libraries' stripped sizes are n/a.
```

- `Stripped` is 32 bytes **more** than `Bytes` for nearly every Blood library (48
  for totp): they come out already stripped, and signing again adds a little
  (the last part is inference).
- The Blood libraries hold data: genpass and health carry word lists. No size was measured with and without them.
- `libvb_harness.dylib` holds the reference of usage alone (pin `f4d743b`), so
  it is no measure for the other modules.
- "Built from ... uncommitted changes" and the commit are the repo's state when
  the script ran, not when the library was built.

## Timings

`uptime` is above before each run. The one-minute load was under 8 before all
42 runs (highest 7.99); the five-minute load was 9 to 12 and
falling, so other work was still running at times. All fourteen were timed in five minutes. Fastest of three
runs on each side; "Rust" is the Rust through the same C seam:

| Module | Operation | Rust fastest | Blood fastest | Blood / Rust |
|---|---|---:|---:|---:|
| usage | `add`: parse a full record (2,000 entries, 20,000 cells), add 200 uses, write it | 2.491 ms | 0.989 ms | 0.40 |
| usage | `summary`: 3 full records | 3.863 ms | 1.559 ms | 0.40 |
| usage | `entry`: one entry in 3 full records | 2.966 ms | 1.058 ms | 0.36 |
| login_page | normalize, 5,000 mixed addresses | 1.607 ms | 1.234 ms | 0.77 |
| login_page | open, 5,000 mixed | 2.457 ms | 1.655 ms | 0.67 |
| login_page | of_proposal, 5,000 mixed (Rust also does the two suffix-list lookups) | 2.457 ms | 1.456 ms | 0.59 |
| login_page | normalize, 1,000 of a 2,048-byte address | 6.346 ms | 5.131 ms | 0.81 |
| genpass | generate_password, default style | 0.129 us | 0.085 us | 0.66 |
| genpass | strength_line, default style | 0.180 us | 0.092 us | 0.51 |
| genpass | password_bits, default style | 0.032 us | 0.037 us | 1.16 |
| genpass | human_duration, 11,000 years | 0.105 us | 0.080 us | 0.76 |
| csv | csv | 4.250 ms | 5.002 ms | 1.18 |
| totp | code_at, SHA-1 | 0.468 us | 0.463 us | 0.99 |
| totp | code_at, SHA-256 | 0.745 us | 0.466 us | 0.63 |
| totp | code_at, SHA-512 | 0.856 us | 0.631 us | 0.74 |
| totp | parse_otpauth | 0.720 us | 0.443 us | 0.62 |
| totp | parse_otpauth, 32 KB URI | 46.176 us | 35.932 us | 0.78 |
| totp | piece_for | 0.951 us | 0.593 us | 0.62 |
| totp | join | 0.716 us | 1.017 us | 1.42 |
| item | `json`, large ID | 0.120 ms | 0.136 ms | 1.14 |
| item | `photos`, large ID | 0.103 ms | 70.040 us | 0.68 |
| item | `search_text`, large ID | 85.880 us | 65.540 us | 0.76 |
| item | `json`, card | 0.670 us | 0.400 us | 0.60 |
| item | `display_title`, card | 0.770 us | 0.410 us | 0.53 |
| item | `search_text`, card | 0.920 us | 0.440 us | 0.48 |
| item | `from_wifi_qr`, a code | 0.640 us | 0.770 us | 1.20 |
| item | `kinds`, the table | 0.630 us | 0.540 us | 0.86 |
| idscan | `mrz`: a passport page, 31 lines | 4.680 us | 4.550 us | 0.97 |
| idscan | `aamva`: a US licence barcode, 24 elements | 1.640 us | 0.950 us | 0.58 |
| idscan | `printed`: a licence's two sides, 23 lines | 6.080 us | 4.240 us | 0.70 |
| merge | entry: one login read and written | 3.970 us | 3.920 us | 0.99 |
| merge | versions: 6 of a login, edits apart | 23.140 us | 23.760 us | 1.03 |
| merge | versions: 6 with 20 KB of notes | 71.790 us | 84.470 us | 1.18 |
| merge | versions: 6 without change times, all ties | 17.280 us | 18.850 us | 1.09 |
| merge | combine: a login added twice | 8.910 us | 9.520 us | 1.07 |
| code_import | migration: 1,000 codes in one link | 0.470 ms | 0.349 ms | 0.74 |
| code_import | export: Aegis, 1,000 codes | 0.743 ms | 0.467 ms | 0.63 |
| code_import | export: 2FAS, 1,000 codes | 0.801 ms | 0.487 ms | 0.61 |
| code_import | export: 1,000 otpauth lines | 0.411 ms | 0.305 ms | 0.74 |
| code_import | plan: 200 codes, 1,000 logins | 1.287 ms | 1.075 ms | 0.84 |
| health | analyze_with_usage, 5,000 logins, replies for a tenth, 3 records | 86.451 ms | 60.601 ms | 0.70 |
| health | analyze, the same logins, no replies | 77.591 ms | 51.748 ms | 0.67 |
| health | breach_prefixes, the same logins | 3.910 ms | 3.274 ms | 0.84 |
| health | analyze, no logins | 0.000 us | 18.000 us | n/a |
| health | estimate_bits, 13 characters | 6.000 us | 20.000 us | 3.33 |
| health | estimate_bits, 20,000 characters | 1.051 ms | 1.229 ms | 1.17 |
| behind | unseen_devices, 8 devices, 10,000 calls | 2.308 ms | 1.005 ms | 0.44 |
| behind | of_devices, 8 devices, 10,000 changes | 35.000 us | 37.000 us | 1.06 |
| behind | of_entries, 10,000 logins, 8 devices | 0.683 ms | 0.268 ms | 0.39 |
| picture | blur 2048x2048, sigma 2 | 2.743 ms | 1.998 ms | 0.73 |
| picture | blur 2048x2048, sigma 12 | 7.312 ms | 6.442 ms | 0.88 |
| picture | blur 255x255, sigma 12 (1 thread) | 0.740 ms | 0.681 ms | 0.92 |
| picture | resize 2048x2048 to 1000x1000 | 2.951 ms | 2.955 ms | 1.00 |
| picture | resize 255x255 to 1024x1024 (1 thread) | 1.660 ms | 1.660 ms | 1.00 |
| picture | whiten 2048x2048, 3 and 0.7 | 10.108 ms | 9.822 ms | 0.97 |
| picture | fft2 1024x1024 | 3.288 ms | 3.678 ms | 1.12 |
| picture | fft2 16384x1 (1 thread) | 0.225 ms | 0.209 ms | 0.93 |
| picture | xcorr 512x512 | 2.227 ms | 2.391 ms | 1.07 |
| picture | noise 1024x1024 (1 thread) | 2.065 ms | 1.917 ms | 0.93 |
| picture | fbm 1024x1024, 5 octaves (1 thread) | 10.235 ms | 10.391 ms | 1.02 |
| picture | from_rgba 2048x2048 (1 thread) | 2.400 ms | 1.689 ms | 0.70 |
| picture | to_rgba 2048x2048 (1 thread) | 1.852 ms | 2.043 ms | 1.10 |
| picture | conv_encode 160 bits (1 thread) | 0.250 us | 0.250 us | 1.00 |
| picture | conv_decode 0 bits: the call alone | 0.460 us | 0.710 us | 1.54 |
| picture | conv_decode 160 bits (1 thread) | 24.170 us | 16.710 us | 0.69 |
| picture | conv_decode 16,000 bits (1 thread) | 6.555 ms | 1.598 ms | 0.24 |
| password_import | import (Kotlin) | 15.070 ms | 7.610 ms | 0.50 |
| password_import | import (Swift) | 79.280 ms | 7.610 ms | 0.10 |
| list_model | mixed: search "site" + Name (Kotlin) | 3.576 ms | 0.882 ms | 0.25 |
| list_model | mixed: search "site" + Name (Swift) | 11.763 ms | 0.882 ms | 0.07 |
| list_model | mixed: search "zz" (few) + Name (Kotlin) | 3.195 ms | 0.709 ms | 0.22 |
| list_model | mixed: search "zz" (few) + Name (Swift) | 5.987 ms | 0.709 ms | 0.12 |
| list_model | mixed: Name, sections (Kotlin) | 76.316 ms | 1.289 ms | 0.02 |
| list_model | mixed: Name, sections (Swift) | 17.595 ms | 1.289 ms | 0.07 |
| list_model | mixed: Newest (Kotlin) | 36.525 ms | 1.040 ms | 0.03 |
| list_model | mixed: Newest (Swift) | 3.636 ms | 1.040 ms | 0.29 |
| list_model | mixed: Label (Kotlin) | 67.681 ms | 1.376 ms | 0.02 |
| list_model | mixed: Label (Swift) | 5.694 ms | 1.376 ms | 0.24 |
| list_model | mixed: Username (Kotlin) | 70.369 ms | 1.480 ms | 0.02 |
| list_model | mixed: Username (Swift) | 15.531 ms | 1.480 ms | 0.10 |
| list_model | logins: search "site" + Name (Kotlin) | 1.595 ms | 1.066 ms | 0.67 |
| list_model | logins: search "site" + Name (Swift) | 15.213 ms | 1.066 ms | 0.07 |
| list_model | logins: search "zz" (few) + Name (Kotlin) | 0.412 ms | 0.687 ms | 1.67 |
| list_model | logins: search "zz" (few) + Name (Swift) | 6.531 ms | 0.687 ms | 0.11 |
| list_model | logins: Name, sections (Kotlin) | 3.160 ms | 1.290 ms | 0.41 |
| list_model | logins: Name, sections (Swift) | 16.089 ms | 1.290 ms | 0.08 |
| list_model | logins: Newest (Kotlin) | 1.197 ms | 1.004 ms | 0.84 |
| list_model | logins: Newest (Swift) | 3.901 ms | 1.004 ms | 0.26 |
| list_model | logins: Label (Kotlin) | 2.723 ms | 1.339 ms | 0.49 |
| list_model | logins: Label (Swift) | 6.093 ms | 1.339 ms | 0.22 |
| list_model | logins: Username (Kotlin) | 1.487 ms | 1.651 ms | 1.11 |
| list_model | logins: Username (Swift) | 14.368 ms | 1.651 ms | 0.11 |

- health with no logins: Rust is below the table's resolution (0.000 ms), Blood
  0.018 ms. The binary's own ratio of the fastest was 154 in the first run.
- list_model: Blood's time includes reading the vault's frame; the Kotlin and
  Swift hold their entries already. So the comparison is against Blood.
- password_import: `Blood, read alone` and `ask alone` are in the module's table.

## Weak points

**a. list_model's rule.** What the tests have that the porting agent did not
write is the apps' own source, compiled unchanged and run. What it wrote: the
rule (`rule.rs`), the reasons for each difference, the hand-written examples and
the Blood. Tests compare Blood with the rule; the apps are only compared with
the rule and their differences sorted into named kinds, with a limit for each.
So a wrong rule would pass if its difference had a name. I ran both apps against
the rule on 10,000 random cases of each of two seeds. Compared by the crate's
own `why` (which ignores nothing it can name), without the cases that set a
second factor in the question:

| Seed | Rule = both apps | = Kotlin only | = Swift only | apps differ, rule is neither | **both apps agree, rule differs** |
|---|---:|---:|---:|---:|---:|
| 3340 | 7556 | 1855 | 123 | 164 | **45** |
| 424242 | 7671 | 1731 | 131 | 147 | **37** |

Most of the last column is not visible (49 of the 82: a group's key only) or is
lower-casing, mostly a last sigma as in `οδος` (16). Kinds can overlap. The rest: rows equal but for case (7), a letter
section (5), and one each of file order, groups joined, a title's letter, row
order and search. In those the port changes what both apps do now. Whether
that is wanted is a decision for a person, not something a test shows.

**b. password_import's runners.** Rebuilt by `build-runners.sh`, exit 0. The
three-way counts held: 706 vectors, 60 where Swift differs from Kotlin, 16
where the documented Kotlin does. On 5,000 random cases: 278 and 91, Blood 0
from the documented Kotlin.

**c. picture and threads.** `BLOOD_THREADS=1` and `=8`: 1,754 vectors and
2,000 random cases each, 0 mismatches, but for the 15 NaNs named above.

**d. Wipe tests.** One wipe was taken out of a copy of each and the check run:

| Module | With a wipe removed | Plants a secret of its own |
|---|---|---|
| csv | 32 copies left | yes |
| totp | `parse_otpauth heap 9`, exit 1 | no |
| item | 1 left (two calls) | yes |
| idscan | copies left after `mrz` | yes |
| code_import | heap 9 to 18, exit 1 | no; and not run by `cargo test` |
| picture | not possible: it watches the Rust reference, not Blood | n/a |

genpass, login_page, merge, health, behind, password_import and list_model have
no test in the harness that looks for secrets the Blood library leaves behind.

## Not run

- `blood test --asan` (claimed in `blood/usage/HARDENING.md`; not in the task).
- picture's 3 `#[ignore]`d branch tests; the branches' integration tests for
  usage, login_page, behind and picture.
- Anything on Android, iOS, Linux or x86-64.

## Summary

"Harness: pass" is every test of the crate, 0 mismatches, 0 traps, nothing
skipped.

| Module | check, lint findings, test, test --release | Harness | Vectors | Extra differential: mismatches | Mutation caught | Pin is branch tip | Branch tests (+ integration tests) | Library bytes | Fastest Blood/Rust | Highest 1-min load before a run | Findings |
|---|---|---|---|---|---|---|---|---|---|---|---|
| usage | ok, 0, 15, 15 | pass | yes | 50,000: 0 | yes | yes f4d743b | 15 passed | 416110 | 0.36 to 0.40 | 7.99 | none |
| login_page | ok, 0, 20, 20 | pass | yes | 50,000: 0 | yes | yes c9d8299 | 18 passed | 201331 | 0.59 to 0.81 | 7.59 | no Blood wipe test |
| genpass | ok, 0, 12, 12 | pass | yes | 50,000: 0 | yes | yes 65ca4bd | 9 passed (+2) | 201552 | 0.51 to 1.16 | 7.54 | no Blood wipe test |
| csv | ok, 0, 18, 18 | pass | yes | 50,000: 0 | yes | yes 3a7e3be | 12 passed (+1) | 399580 | 1.18 | 7.54 | slower than Rust; wipe test ignores the library override |
| totp | ok, 0, 35, 35 | pass | yes | 50,000: 0 | yes | yes 5c9db35 | 22 passed (+5) | 466013 | 0.62 to 1.42 | 7.50 | wipe check has no planted secret |
| item | ok, 0, 19, 19 | pass | yes | 50,000: 0 | yes | yes 778e840 | 17 passed (+5) | 317725 | 0.48 to 1.20 | 6.89 | none |
| idscan | ok, 0, 32, 32 | pass | yes | 50,000: 0 | yes | yes 76ab7ea | 32 passed (+2) | 333567 | 0.58 to 0.97 | 6.74 | none |
| merge | ok, 0, 23, 23 | pass | yes | 50,000: 0 | yes | yes f20e784 | 1 passed (+36) | 515614 | 0.99 to 1.18 | 6.68 | no Blood wipe test; not associative with deletions (documented) |
| code_import | ok, 0, 22, 22 | pass | yes | 50,000: 0 | 2nd yes; 1st was an equivalent change | yes 6fa515b | 3 passed (+30) | 465844 | 0.61 to 0.84 | 7.06 | wipe check not in cargo test |
| health | ok, 0, 26, 26 | pass | yes | 50,000 + 20,000 vaults: 0 | yes | yes d623a18 | 24 passed (+2) | 581839 | 0.67 to 3.33; no logins: about 150 | 7.76 | no Blood wipe test; two small calls slower |
| behind | ok, 0, 16, 16 | pass | yes | 50,000: 0 | yes | yes eabe8e0 | 18 passed | 383295 | 0.39 to 1.06 | 6.70 | none |
| picture | ok, 0, 17, 17 | pass | yes | 5,000: 0 | yes | yes bcfd1b8 | 26 passed, 3 ignored | 451632 | 0.24 to 1.54 | 6.33 | NaN bits; wipe test covers Rust only |
| password_import | ok, 0, 18, 18 | pass | yes, after a build first | **50,000: 1 mismatch** | yes | n/a | n/a | 267464 | 0.50 of Kotlin, 0.10 of Swift | 5.89 | final sigma case; vectors binary panics from clean |
| list_model | ok, 0, 29, 29 | pass | yes | 50,000: 0 | yes, by 1 random case, no vector | n/a | n/a | 366819 | 0.02 to 1.67 of Kotlin, 0.07 to 0.29 of Swift | 7.80 | rule not independent |
| harness-kit | n/a | **1 FAILED**, 9 passed | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | stale test |

## Claims that did not hold

1. **harness-kit's own tests do not pass.** `loads_calls_and_sees_traps` fails (`harness-kit/tests/lib.rs:22`, left `None`, right `Some("{\"last_used\":{}...")`): it still sends JSON `[]` to `vb_usage_summary`, whose seam is binary now. The kit is not broken: with a right frame, in a copy, the test passes. The other 9 pass.
2. **password_import does not match its reference on every input.** 1 of 50,000 random cases (seed 24681357, case 12568): a host ending in Σ after `İ<U+FEFF>_<U+200D><U+200D>`: reference `ς`, Blood `σ`. Four other seeds: 0. "Known and left" in `blood/password_import/DIFFERENCES.md` does not name this case.
3. **password_import's vectors do not come out of a clean target directory.** The `vectors` binary panics until `cargo build --release -p vb-password-import` was run. Then the file is the same byte for byte.
4. **list_model: "matches" means "matches a rule its own author wrote".** On 37 and 45 of two runs of 10,000 random cases (cases with a second factor set in the query left out) both apps agree with each other and not with the rule. See weak point a.
5. **code_import's memory check is not part of its tests.** `harness-code_import/wipe/check.c` is run by hand only. By hand it passes.
6. **`scripts/loc.sh` does not compare like with like.** Its Rust column is the code before hardening for every module but usage, and its Blood column counts word lists and copied files.

