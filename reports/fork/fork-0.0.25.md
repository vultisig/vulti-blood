# The fork on upstream 0.0.25

Begun 2026-12-27, 07:46 UTC. Branch `vulti/all-0.0.25` in vultisig/blood; the older ones stay. The Mac keeps 0.0.23 until this says "whole".
**Not whole yet.** Nothing ships; no cryptographer has reviewed it.

## What moved

0.0.25 is upstream's 427981f4. Ours were 11 commits on 0.0.23. Tried one at a time, 3 went on cleanly and 8 had conflicts.

| Commit | On 0.0.25 |
|---|---|
| `@constant_time` | small conflict: one more field in a signature |
| `--emit KIND,ir`, `--opt` listings | clean |
| **trap wipes** | **words 44 and 45 of a thread's block, which held our list, are upstream's now (its step budgets). Ours are 47 and 48; dev uses 46.** The frame's leave and unwind do both upstream's work and ours |
| `@scrub` | upstream deleted a function we had changed; nothing of ours was left in it. The wire version goes from 31 to 32, as before |
| static libraries | text only |
| kept wipe calls | clean |
| masks stay masks | upstream's new `-O` arguments for the linker stand before ours; the tests say both |
| inline copies | **the first half (tiny helpers starved) is dropped: upstream's de04d7f0, in 0.0.24.** The second (a chain followed to its end) stays |
| warning under `@scrub` | clean once the others were in |
| six expectations | one conflict in a test |
| arm64 masks | clean |

One commit is new: a test upstream added since also names the wire version.

## Checked so far

Branch at `f81cf33e`; compiler `blood` SHA-256 `901550667b71c4a2`, built by upstream's own 0.0.23 with `--dev`, then its std store.

- The 34 test files our commits touch, one by one: 14 pass so far, among them the trap wipe's three, with its end-to-end test, and `@scrub`'s end-to-end test. None has a failed assertion. One was stopped for lack of memory and two were refused by the test runner (`superseded`): they run again. The rest are running.
- `xchacha` on the built-in back end: 1,000,000 compared, 0 mismatches, 6 tests, library `74d06de9a2031153`.

## To run it on another machine

`reports/fork/fork-0.0.25/`. Linux x86-64 with clang 18, valgrind, Rust, git and python3; about 40 GB of disk, and **not two compiler builds or test files at once in 16 GB: each takes up to 7 GB**.
The Rust harnesses take crates from a clone of vultisig/vulti (read only) named by a path of the Mac: give your clone as `VULTI`.

```sh
export R=/opt/b25 VULTI=/path/to/a/clone/of/vulti     # and from the root of vulti-blood, for all below
K=reports/fork/fork-0.0.25
bash $K/setup.sh fork                                  # upstream's own 0.0.23 (sum checked) builds the branch, then its std store
```

Results are lines in `$R/res/`; send those files, with the failures quoted. **Each part below is one machine's work**, first things first.

| Part | Commands |
|---|---|
| A. The Mac library (this session's machine) | `mac.sh cases`, then `mac.sh residue`, then `mac.sh broken 1/6` (about 96 copies); `2/6` to `6/6` are the rest |
| B. The primitives | `ports.sh own xchacha mlkem mldsa frost p256 p384 keys`, the same with `clang`, then `ct.sh`, then `broken-primitives.sh`. `keys` needs `reports/crypto/linux-keys-harness.patch` in `$R/ports-*` to link on Linux |
| C1. Ports above, one half | `ports.sh own` and `clang` with `shares seal seal3 vault3 unlock cosign passkey pairing pqid quick`; then `broken.sh` with the same |
| C2. The other half | the same with `siterules sshroot actlog emergency vault sync merge device sites vaults totp` |
| D. The compiler's own suite | `setup.sh plain`, then `suite.sh 1/3`, `2/3`, `3/3`, on three machines or one after the other. It can be stopped and started again. A file that fails on plain 0.0.25 too says nothing of the fork: only a difference counts |
| E. Speed | alone on a quiet machine, when A to C are done; not written yet |

`ports.sh` was tried here (`ports.sh own xchacha`: 1,000,000 compared, 0 mismatches). `mac.sh`, `ct.sh`, `broken*.sh` and `suite.sh` are my earlier runs' commands put in files and **not tried in this form**.

## vulti/ui-all on 0.0.25

Merged for a trial, not kept: `e63e3896` with 0.0.25 has conflicts in 29 files. 13 are the compiler's, std's or docs' and go when it merges this branch instead. 3 are `apps/bterm` (main, main_tests, worker).
13 are `pkg/ui`: `a11y.blood`, `android/access.blood`, `gpu/encode.blood`, `linux_shell_tests.blood`, `mac/shell_mac.m`, `motion/motion.blood`, `motion/spring.blood`,
`overscroll_tests.blood`, `step.blood`, `ui_host_abi.h`, `view.blood`, `win/shell_win.c`, `win/text_win.c`.
