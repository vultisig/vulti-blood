# The fork on upstream 0.0.25

Begun 2026-12-27, 07:46 UTC. Branch `vulti/all-0.0.25` in vultisig/blood; the older ones stay. The Mac kept 0.0.23 until this said "whole".
**Whole, 2026-12-28, 00:50 UTC, on Linux x86-64:** what the ports, the Mac library and the compiler's suite did on 0.0.23 they do on 0.0.25. Nothing was run on a Mac or on arm64. Nothing ships; no cryptographer has reviewed it.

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

## Sources that 0.0.25 refuses

Upstream's borrow checking became stricter (410ee66c, 81988f32), and plain 0.0.25 refuses the same. In the ports 5 functions were refused, all falsely, for one form: an element that a loop lends is put into a list by its index (our upstream issue 01, now met in more places).
Mended so that 0.0.22, 0.0.23 and 0.0.25 take them, with no output changed:

- `sjson.blood`, `Val.fields`, one line, in the source and its 21 copies: the element is made from the document and its place;
- `code_import.blood`, `members_of`: it notes which value belongs to which name and fills its list afterwards.

`blood check` then takes all 56 port packages on 0.0.22 and 0.0.25. `sjson` 12 of 12 tests and `code_import` 9,848 comparisons, 0 mismatches, on both.

**In the app it found a true fault.** `let x = password; std.text.zeroize(mut x)`, with `password` borrowed, wipes a silent copy on 0.0.23 and leaves the text. 0.0.22 refused the form, 0.0.23 lets it through, 0.0.25 refuses it again.
6 functions of the app were refused, none in `ui_shell`, `ui_keys` or `blood/net`; the ports and the Mac library have no such wipe. `fork-0.0.25/app-check.sh` is the check, about 3 minutes.

## Checked

Branch at `f81cf33e`; compiler SHA-256 `901550667b71c4a2`, built by upstream's own 0.0.23 with `--dev`, then its std store. Other machines built the same bytes. "Both" is the built-in back end and clang 18.

| | What | Result |
|---|---|---|
| A | The Mac library, 24 parts, both, two seeds | 0 wrong, 0 traps, at three states of the sources: 7,116,144 cases, 7,000,260, and main at `f8f9e39b` |
| | its broken copies, every sixth | 95 of 95 caught |
| | search of memory after each object's end; every block as it is freed; both | no secret left |
| B | xchacha, mlkem, mldsa, frost, p256, p384, keys | 213,345,974 compared for each back end, 0 wrong; ACVP; constant time as accepted; 36 of 37 broken copies, the 37th by Blood's own tests |
| C1 | shares, seal, seal3, vault3, unlock, cosign, passkey, pairing, pqid, quick; both | 28,153,257 compared, 0 wrong; 172 of 172 broken copies; quick's 27 again with a sharper test |
| C2 | siterules, sshroot, vaults, actlog, emergency, vault, sync, merge, device, totp; both | 0 wrong; broken copies caught, two of sync's only at 25 % of its cases (`fork-0.0.25/res-C2/`) |
| | sync, vault, quick, idscan, csv, login_page, vaults at newer sources; both | 0 wrong |
| D | the compiler's own suite whole, 1,194 files, on the fork and on plain 0.0.25 | no test fails on the fork alone; 24 tests in 11 files fail on both (`fork-0.0.25/res-D*`). Not covered: arm64 and macOS as hosts |
| | std and the language, compiled by the fork itself | 374 files dev, 53 Release: 0 failures |
| E | the app | 559 of 559 fast tests with its own compiler (0.0.23); 0.0.25 refuses none of its functions. **The app was not built with 0.0.25** |

**Two of our tests had gone blind and were mended.** Both looked for leftovers after the call, when the block that held one could have been used again; which block that is changes with the compiler. quick's test and the search over every call now hold freed blocks until they have looked.
Not caught at the time of writing: three broken copies of the search over every call, which leave search words and a site.

## Speed against 0.0.23

The Mac library's calls beside the Rust, the same sources built by both compilers, each with both back ends; 86 rows, two rounds in turns (`fork-0.0.25/res-E/`).

- **Nothing that was faster than the Rust is slower than it now.** Rows over 1.00 were so before: `HiddenPicture.hide` 1.11 to 1.14, `EmergencyKey.fromPicture` 1.02 to 1.07, `sealEmergencyKey` about 1.00.
- **One row is slower because of 0.0.25: `siteLabels`, built-in back end, 1.06 before and 1.11 now,** five rounds each, spreads apart. The five other rows that looked slower in two rounds (`totpCode`, `QuickStore.toBytes` twice, a session's end, `SecureSession`) are the same in five.
- Views of a list are faster: 0.72 to 0.66, 0.57 to 0.52 with the built-in back end.
- These are the sources of 27 December, noon. `siteLabels` was written anew after that. Today's, three rounds: 0.85 on 0.0.23 and 0.86 on 0.0.25 with the built-in back end, 0.86 and 0.87 with clang (`res-E/site-labels-anew.txt`). So no row is left that 0.0.25 makes slower than the Rust.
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
| E. Speed | alone on a quiet machine: `speed.sh <folder> f23=<blood> f25=<blood>` |

`setup.sh`, `ports.sh`, `mac.sh cases` and `app-check.sh` have run in this form; the others were made from my earlier runs' commands.

## vulti/ui-all on 0.0.25

Merged for a trial, not kept: `e63e3896` with 0.0.25 has conflicts in 29 files. 13 are the compiler's, std's or docs' and go when it merges this branch instead. 3 are `apps/bterm` (main, main_tests, worker).
13 are `pkg/ui`: `a11y.blood`, `android/access.blood`, `gpu/encode.blood`, `linux_shell_tests.blood`, `mac/shell_mac.m`, `motion/motion.blood`, `motion/spring.blood`,
`overscroll_tests.blood`, `step.blood`, `ui_host_abi.h`, `view.blood`, `win/shell_win.c`, `win/text_win.c`.
