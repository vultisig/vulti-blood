# Move to Blood 0.0.27: the core, proved again

2026-12-30, step 3 of `../move-0.0.27-BRIEF.md`. Linux x86-64 (4 cores, 15 GB, one shared cloud machine) and, by emulation, arm64.
vulti-blood 9c4ad59d; the Rust is vultisig/vulti 3f6bfc16 (each harness: the commit its manifest names). No port, harness or script was changed.
Nothing here ships; no cryptographer has reviewed it. Files named below are in `core/`.

**The compiler.** `vulti/all-0.0.27` at 907a23072, release-built by upstream's 0.0.27 tarball (`blood-0.0.27-linux-x86_64.tar.gz`, SHA-256 `cf8ed842...0e28878a`, checked): `blood 0.0.27 (#df019716, store vintage #b6a0044a)`, SHA-256 `8f7c88375d6061b23a421abea1cdc0f1afaaf37129958c343f9677c21bee49d9`: **the same file as the fork session's.** Its own std-store built with it. The 0.0.22 beside it in every comparison is the installed stock one (#22a8a91f), whose library is the core report's to the hash (`260e631dcec2f9b1`).

**A later compiler, 565f42c7.** While this ran, `compiler.md` named `vulti/targets-0.0.27` at 565f42c7 (#a0f86f39) as the one to use. Built here the same way: SHA-256 `f77f9ca7f8b27d60757b2b9268a34e229b819e658cc873dbdb2f5792b49b712b`, the fork session's. The library it makes is not 907a23072's byte for byte (code 3,200 bytes longer on the own back end; the stripped shared library is the same size, 5,355,856, clang 5,396,808). **Run again on it, x86-64, with the same results** (`on-565f42c7.txt`): 24 parts, two seeds, both back ends, 7,120,312 cases, 0 wrong; `residue.sh` nothing left behind; `threads.sh` 6 rows right on both; the freed-block search 0 places on both; `harness-ct` on the six primitives as below, line for line; `harness-quick`'s wipe test fails in the same way. **Not run on it:** the broken copies, the other harnesses, arm64, the speed table. Everything else on this page is of 907a23072.

**On main's head, f1d2bdd9, by the pin 565f42c7b (2026-12-31).** Everything else on this page is of vulti-blood 9c4ad59d. x86-64: 24 parts, two seeds, both back ends, 7,120,312 cases, 0 wrong, 0 traps; arm64 under qemu the same count, 0 wrong, 0 traps (`differential-arm64-main-pin.txt`); x86-64 also: `residue.sh` nothing left behind (384 arguments of 338 calls); `threads.sh`, with its cache moved, 6 rows right and 5 of 5 broken copies caught; the freed-block search 0 places, 36 programs on each back end. arm64: 96 runs, 7,120,312 cases, 0 wrong (`core/differential-arm64-main-pin.txt`). The 23 harnesses: all pass, `quick` with its mend (`core/harnesses-main-pin.txt`); ACVP ML-KEM 167 of 167, ML-DSA 235 of 235.

**What the quick mend costs** (main 0cd6dad7 with and without it, 5 runs in turns, own back end): not to be told from noise; medians 48.1 and 48.3 ms (1,000 logins, no memo), 519.6 and 527.4 ms (10,000), 10.9 and 11.8 ms, 141.4 and 146.4 ms (a memo of all), the runs overlap in every row.

**Limits of "nothing left behind".** `residue_*.c` opens `/proc/self/maps` on the stretch of stack that the call has just left, and can write over what it looks for (shown by the Wear session). So `residue.sh` here shows the heap; for the stack it can miss. The Wear session's search, with each call on a stack of its own (`checks/wear/residue.sh`), is the one to rely on for the stack; I did not run it.

**On main's head of 31 December, 0cd6dad7** (after the changes of `wire.blood`, `splitQr` and quick), by the pin, x86-64: 7,121,768 cases, 0 wrong, 0 traps; residue, threads (5 of 5 caught), the freed-block search and the search for pieces (`freed/pieces.sh`) clean on both back ends (`core/on-main-pin.txt`). arm64 of this commit was not finished (the machine was restarted); what ran, 26 runs, had 0 wrong. It ran whole on b32fcaf20, below.

**A fault of the scripts, and main again from a clean folder (1 January 2027).** From 039b37613 (on main since 87117aba0, 31 December 18:22 UTC) `build.sh` could not start from the copy that `run.sh` makes, and the libraries of a run before, where there were any, stayed and were compared; the lines for each part were green, the last line was red. One result came from such libraries, my own of the picture branch at e38b01106; it was never given out. No other session had one. Now `build.sh` writes beside each library what it was made of, and every script that is given one asks (`build.sh --is-fresh`) and stops when it is missing, of other sources, or by another compiler; `mac/blood-ffi/fresh-check.sh` proves it, 17 of 17 broken copies caught (`vulti-wip/fresh-library` 61e005591). Main 286eda071 by the pin, both libraries built in the run: 7,121,768 cases, 0 wrong, 0 traps; residue, threads, freed blocks and pieces clean (`core/on-main-pin.txt`).

**Main with the picture branch in it, 50bffda7e (1 January 2027).** Its library sources are those of 500221968 and b32fcaf20 (`build.sh --is-fresh` takes the libraries tested there), so their results are main's: x86-64 7,121,768 cases and arm64 under qemu 7,121,768 cases, each 24 parts, two seeds, both back ends, 0 wrong, 0 traps (`core/differential-arm64-picture-pin.txt`). The memory search on arm64, both back ends: 15 programs, nothing left behind, no fault (`core/residue-arm64-pin.txt`). `--is-fresh` takes the arm64 libraries on 27ad94505 too.

**wasm32, 24 parts, two seeds, main 286eda071 by the pin** (`core/wasm32-pin.txt`): 3,560,884 cases, 0 traps, 2 wrong, both the same case, `hidden_picture_hide` of `opening`; broken copies 9 of 9 caught. **The cause is the host's `powf`, not the core:** with glibc's functions given to the same file both seeds have 0 wrong. `hide` tries one strength after the other until its own test passes; Node's `powf` makes that picture need one try more, so 69 % of its bytes differ, by up to 61. The key is found in it all the same, with glibc's functions too.

**`open-parts`, 7ee926048, by the pin, x86-64:** log and reconcile, two seeds, both back ends, 0 wrong; 77 of 77 broken copies caught; residue and `unlock-parts.sh` clean.

## What is not green

1. **`harness-quick`, `tests/wipes.rs` fails on 0.0.27** (`quick.txt`). After `rebuild` of the large set one whole 32-byte copy of a name's slot key is on the dead stack; the test allows that for the device key only. With stock 0.0.22 on this machine the test passes (0 pieces); with 0.0.27 it fails on both back ends. Nothing on the heap. **A mend by the core session exists:** `vulti-wip/quick-rebuild-cover` 129b8387. With it, on the pin, x86-64: 40 of 40 runs pass on each back end, no piece of the key found. Not run on arm64: the test starts a child process, which the emulator cannot.
2. **Speed: six rows are over the Rust** on this machine, on 0.0.27 and on 0.0.22 alike (point 4). 0.0.27 puts no further row over. Eleven rows are slower than on 0.0.22 beyond what the runs differ; no cause was proved.
3. **Three checks fail as written, by their own text and not by the library:**
   - `mac/blood-ffi/threads.sh` cannot build its broken copies: 0.0.27 refuses a cache inside the checkout (`cache directory ".../target/mac-threads/broken/cache" is inside checkout`). With the same loop and the cache outside: 5 of 5 caught.
   - `mac/blood-ffi/broken/items.txt` line 20 (`cos` of an `f32` in place of the `f64` one) is no longer broken: upstream's `std/math/trig.blood` now reduces in `f64` (`cos_kernel32(r: f64)`), and the picture is the same. MISSED; it needs another edit.
   - `harness-ct/check.sh mldsa` says NOT ACCEPTED: the same places under other function names (point 5). `harness-ct/accepted/mldsa.txt` needs the new names.
4. **The arm64 fault is the search program's, not the library's** (found 2026-12-31). The memory search for the emergency key ended in a segmentation fault in 2 of 6 runs on 907a23072's clang library. On the pin's (565f42c7b, `0345be2b3c010b9e`), with `checks/wear/where.c` linked: 2 faults in 12 runs, both at one instruction of `look()`, `mac/blood-ffi/residue_look.h:59`, main thread, at an address that is in no mapping: it reads a range that `/proc/self/maps` listed and that was given back meanwhile. The same calls with `look()` emptied: 8 of 8 clean. 30 runs were asked for; stopped at 12, as both faults were alike. The faults of the first library had no handler and are taken to be the same. **Mended on main** (ae4a793ae, edba54cea, the Wear session's): each piece is copied through a pipe, and a page that went is counted and ends nothing. With it, on main 50bffda7e's libraries, the emergency key's search ran 6 times on each back end: 12 of 12 ended, nothing left behind. Six runs on clang's alone would not show a fault of 4 in 18 gone (about one chance in five of seeing none); the reader's own test does, natively: 32,000 looks beside a thread that maps and unmaps, 0 wrong. That test cannot run whole under qemu 8.2.2, which ends by a fault of its own; without the second thread it passes (101 looks, 0 wrong). So on arm64 the reader beside moving memory is not proven.
5. **A broken copy that neither compiler catches:** `mac/blood-ffi/broken/reconcile.txt`, `ADDED_ALONE_MAX` 5 to 6: 0 wrong of 1,896 cases with 0.0.22 as with 0.0.27 (three runs each). The cases of seed 7 never reach that bound. Not the compiler's; the line or the cases need mending.

## 1. The library against the Rust

`mac/differential/run.sh 1`: 24 parts (the 25th, threads, is `threads.sh`), two seeds, own back end and clang.

| | Cases | Wrong | Traps |
|---|--:|--:|--:|
| x86-64, both seeds, both back ends (`differential-x64.txt`) | **7,120,312** | 0 | 0 |
| the same on 0.0.22 (core report) | 7,120,312 | 0 | 0 |
| arm64 under qemu, both seeds, both back ends (`differential-arm64.txt`) | **7,120,312** | 0 | 0 |

The arm64 library is cross-built by the fork (`--target aarch64-unknown-linux-gnu`); the cases, with the Rust's answers in them, come from the x86-64 case program (`arm64-diff.sh`). Case counts by part are those of x86-64.

**Broken copies** (594 in `mac/blood-ffi/broken/` without threads; each built and run; `broken-x64.txt`): **592 of 594 caught.** The two misses: the cosine copy of item 3 (caught by 0.0.22 on the same cases, 153 wrong: std changed) and the copy of item 5 (missed by 0.0.22 too). The core session had run 5 on 0.0.22.

## 2. The harnesses

**All 45 harnesses that compare a Blood library with the Rust have passed on the pin, x86-64,** the 3 picture ones on the picture branch, which is on main since d43758af3. The 23 below have a workspace of their own (on main: `core/harnesses-main-pin.txt`). The other 22 are in the root workspace, which followed `BLOOD_VERSION` (0.0.22), so nobody had run them on 0.0.27 before 2026-12-31 (`core/harnesses-root-pin.txt`): behind, blob, code_import, csv, device, genpass, health, idscan, item, list_model, login_page, merge, password_import, psl, share, sjson, totp, usage (`harness/`) and vaults on main 0cd6dad7, 0 failed; picture, picture_gallery and picture_key on `vulti-wip/picture-speed`. On main 0cd6dad7 picture_gallery failed (`rem_euclid`, below); the mend is on main since 039b3761, and the three have not been run on main itself. Not counted: harness-ct (section 5), harness-nonce-residue (the Rust alone), and 9 folders without tests of a Blood library (kit, sites, rules, helpers, import-rust, list-rust, agent-blood, agent-net, agent-tools).

**The first find there:** harness-picture_gallery fails on 0.0.27 (`math`, `vectors`): std's `f32.rem_euclid` gives 0 where a tiny negative number rounds up to the whole divisor; the Rust and 0.0.22 give the divisor. By reading, no picture changes. Mended by a function of the gallery's own, on main since 039b3761.

**Std's functions of numbers, by name:** all of `f32`, `f64`, the integers and `num` that differ between v0.0.22 (0d07ddcf8) and 565f42c7b were listed, and looked for in the ports and in `mac/blood-ffi`. Called there: `max`, `min`, `signum`, `trunc`, `rem_euclid`, `saturating_add`, `saturating_sub`, `saturating_mul`, `to_u16`, `wrapping_add`. Read side by side: `rem_euclid` alone gives other values; `max` and `min` may give another NaN of two NaNs.

**Std's functions for text, bytes, sorting, hashing and maps:** 321 definitions differ in those files, too many to trust to reading; 100 of them are in the library or called by name. So one program (`core/std-same/`) calls the public functions the ports use, built by 0.0.22 and by the pin, and prints a digest of all results: the character functions over every Unicode character, and over 12 seeds of random texts, bytes and numbers compare, find, contains, trim, split, replace, lower and upper case, UTF-8 checks and repairs, the sorts of texts, numbers and pairs with ties (so which of two equal ones comes first shows), dedup, `BTreeMap`, `Map` and `Set` with the order of a walk, decimal, hex and f64 as text. All the same. The control in it, `rem_euclid`, differs, so a difference would be seen. The ports call nothing of `std.hash`. Not covered by it: `std.crypto` (the harnesses' vectors) and 32-bit or arm64 builds.

All 23 `harness-*` that have a `build-blood.sh`: built, `cargo test --release --locked`, the port's own `blood test` and `blood test --release`. One stored file each (`<name>.txt`: commands, counts, library hashes, compiler commit, date). **Every comparison with the Rust: 0 mismatches**, counts as in the 0.0.22 reports.

| Harness | Rust tests | Comparisons | Vectors | Blood tests |
|---|--:|--:|---|--:|
| xchacha | 6 of 6 | 1,000,000 | the draft's | 12 |
| mlkem | 7, ACVP 1 | 1,856,000; 18,560,000 at `MLKEM_N=1000000` | **NIST ACVP ML-KEM-768: 167 of 167** (libcrux 167, portable 147) | 19 |
| mldsa | 9, ACVP 2 | 2,466,994 | **ACVP ML-DSA-65: 235 of 235**, 210 do not apply | 18 |
| p256 | 17 | 3,978,311; seed 2: 3,978,106 | Wycheproof 386 (147 valid, 20 not, 219 refused) | 34 |
| p384 | 16 | 4,018,230; seed 2: 4,018,921 | Wycheproof 407 (168, 20, 219) | 29 |
| frost | 11 | 2,580,000 | RFC 9591, RFC 8032 | 17 |
| keys | 14 (the three files that run on Linux) | both seeds, and against `crypto-seam` | HMAC, HKDF, PBKDF2 | 21 |
| pqid | 8 | 748,298 | 1 | 9 |
| passkey | 10 | 1,431,315 | 2 | 22 |
| seal | 16 | 2,201,576 + 429,047 | 4 | 16 |
| seal3 | 9 | 793,463 | 3 | 9 |
| vault3 | 6 | 764,657 | 3 | 5 |
| sshroot | 11 | 6,612,794 | 2 | 17 |
| shares | 33 | 4,856,051 | | 10 |
| cosign | 5 | 1,125,496 | | 5 |
| emergency | 9 | 7,987,129 | 1 | 6 |
| unlock | 12 | 1,138,200 | | 4 |
| pairing | 10 | 3,005,971 | 1 | 10 |
| quick | **12 of 13** | 11,659,183 | 1 | 9 |
| sync | 13 | 3,153,050 | 2 | 12 |
| vault | 16 | 3,082,836 | 2 | 9 |
| actlog | 16 | 2,476,151 | 1 | 24 |
| siterules | 4 | 22,967,082; 53,567,082 at `VS_CASES=2000000` | | 3 |

ACVP: `vectors/acvp/fetch.sh`, usnistgov/ACVP-Server at 3adf0837, 14 files, each against `vectors/acvp/SHA256SUMS`.
Not failures: `keys`' `random`, `release` and `wipe` tests need macOS, as before. `sync`'s `reconcile_and_resolve` compared 132,004 where the stored file has 132,006 (a count that moves from run to run; 0 mismatches). `vault`'s `versions_of_one_date` split differs (the Rust's hash map order). In `actlog`'s residue test (asserts nothing on it) the inner hash state is found less often than on 0.0.22.

## 3. Secrets left in memory

| | x86-64 own | x86-64 clang | arm64 own | arm64 clang |
|---|---|---|---|---|
| `residue.sh`, 15 programs (`residue-x64.txt`, `residue-arm64.txt`) | nothing left behind | nothing left behind | nothing left behind | 14 programs: nothing; the emergency key's: nothing in 4 runs, a fault in 2 (item 4) |
| the same by the pin 565f42c7b, main 50bffda7e, the mended reader (`residue-arm64-pin.txt`) | nothing left behind | nothing left behind | nothing left behind | nothing left behind; the emergency key's 6 of 6 |
| of them the search over all 335 calls | 380 arguments, 17,229 freed blocks held: of what is not allowed, nothing | the same | the same | the same |
| `freed/run.sh`: 24 parts (1,782,109 cases) and the 12 search programs (`freed-x64-*.txt`) | 0 places free a secret (33 a name) | 0 | not run | not run |
| `threads.sh`, 6 rows, 400 rounds | right, 0 wrong | right, 0 wrong | not run | not run |

On arm64 `residue.sh` ran as a copy with the cross compiler and the emulator in it (`arm64-residue.sh`).
`threads-x64.txt`: `threads.sh` on the loaded machine gave "nothing was tried" in two rows (the threads never met) and missed one broken copy; alone on the machine all rows are right and 5 of 5 copies are caught.

**The wipes, kind by kind** (`wipes.txt`). The source is the same text for both compilers: 322 lines call `std.mem.volatile_zero` (154 of them `defer`), 423 `.wipe(`, 46 `fn wipe`, 53 `black_box`; the library has no `@scrub` and no `@constant_time`. In the code:

| | 0.0.22, handed to LLVM | 0.0.27, handed | 0.0.22, optimised | 0.0.27, optimised |
|---|--:|--:|--:|--:|
| volatile wipes (`memset`, volatile) | 830 | **876** | 1,448 | 1,418 |
| of them: ports and layer / std / runtime | 721 / 109 / 0 | 766 / 109 / 1 | | |
| calls of the fork's wipe at a trap | 0 | 8 | 0 | 9 |

The count went down in 5 functions and up in 27. Read in one of the five (`emergency.seal_emergency_key`, 3 to 2): the two failing exits now share one wipe, and each of the three exits still passes one. The other four were not read; the memory search covers their calls.
`store volatile` (1,670, now 1,003) is no wipe: it is the export frame's saved state, five a call before and three now.

## 4. Speed

`mac/differential/speed.sh`'s program, 89 rows; three rounds, the four libraries in turns, the machine doing nothing else; medians (`speed.md`, `speed-summary.txt`, `speed-runs/`).

**Over the Rust, own back end** (median, and the three runs):

| Row | 0.0.27 | 0.0.22, today |
|---|--:|--:|
| `newLogin` | 1.74 (1.73 to 1.74) | 1.83 |
| `totpFromSecret` | 1.16 (1.15 to 1.16) | 1.10 |
| `planPasswordImport`, 1,000 rows | 1.11 (1.02 to 1.18) | 1.13 |
| `parseOtpauth` | 1.09 (1.05 to 1.10) | 1.08 |
| `KeyShare.fromBytes` | 1.01 (0.96 to 1.05) | 1.03 |
| `HiddenPicture.hide` | 1.01 (0.99 to 1.09) | 1.01 |

The same six on both, and with clang (`newLogin` 1.61). **This machine does not give the core report's "87 of 89" for 0.0.22 itself**: there `newLogin` was 0.77 and only the two picture rows were over. The Rust's `newLogin` takes 1.5 µs here. **Both are right, each for its machine:** the library's bytes are the same (`260e631dcec2f9b1`), and there the Rust took 1.58 µs and Blood 1.23, here 0.92 and 1.70. What in the machine turns it round is not found; the 8 KiB of stack that `newLogin` writes over is 43 % of its instructions, but a copy without it was no faster (five runs in turns). So the column to compare with is today's 0.0.22, measured in the same minutes, and by it 0.0.27 puts no row over the Rust that 0.0.22 has under it. `EmergencyKey.fromPicture` (1.04 and 1.07 in the core report) is 0.99 here.

**Against 0.0.22:** geometric mean of all rows 1.024. Slower by more than 3 %: 35 rows; faster by more than 3 %: 30. Slower with no overlap of the three runs, 11:

| Row | 0.0.27 / 0.0.22 | of the Rust |
|---|--:|--:|
| `EntryIndex.view`, a search, 1,000 logins | 1.22 | 0.73 |
| `VaultLog.toBytes`, 1,000 | 1.20 | 0.38 |
| `VaultLog.deltaPartsFor` a new device, 1,000 | 1.16 | 0.35 |
| `EntryIndex.view`, by date, 1,000 | 1.15 | 0.79 |
| `EntryIndex.view`, "amber" typed, 1,000 | 1.14 | 0.43 |
| the same, 10,000 | 1.13 | 0.25 |
| `EntryIndex.view`, "mail" typed, 10,000 | 1.12 | 0.42 |
| `VaultLog.fromBytes`, 1,000 | 1.12 | 0.71 |
| `VaultLog.sketch`, 1,000 | 1.08 | 0.87 |
| `EntryIndex.view`, "mail" typed, 1,000 | 1.07 | 0.45 |
| `VaultLog.summary`, 1,000 | 1.07 | 0.41 |

The other 24 are in `speed-summary.txt`; their runs overlap (`EntryIndex.view` by name, 10,000: 1.43 by the medians; one of 0.0.22's three runs was slow, 1,779 µs beside 496 and 488, and 0.0.27's were 584 to 777, so this row is probably slower too. An earlier text of this page put the slow run on the wrong side).
**Cause: not found. std's text comparison, suspected in an earlier text of this page, is ruled out:** `std.cmp_long` is inlined into `std.text.cmp` now, the source of both is the same, and together they take 118.9 M instructions where they took 124.4 M, for as many calls (callgrind, the search row). The `VaultLog` rows were not looked at.
Faster: reconcile with one login changed 0.82, `VaultSlot.open` at 1,000 0.84, `Vault.fromBytes` 0.88, `newLogin` 0.89, `siteLabels` 0.90.
Not measured: arm64 (emulation says nothing), a Mac, the primitive harnesses' own speed tables.

### On main 0cd6dad7, five runs, and the causes (2026-12-31)

`core/speed-main-pin.md` has all 89 rows, own back end, the same sources by 0.0.22 and by the pin. 0.0.27 is 4 % slower over all rows (geometric mean). Seven rows are over the Rust by their medians; on 0.0.22 here these are over or at the Rust's time too:

| Call | Rust µs | Blood 0.0.27 µs | of the Rust (runs) | |
|---|--:|--:|--:|---|
| newLogin | 0.87 | 1.50 | 1.72 (1.70 to 1.75) | open |
| totpFromSecret | 0.18 | 0.22 | 1.22 (1.10 to 1.22) | open |
| parseOtpauth | 0.58 | 0.66 | 1.12 (1.10 to 1.12) | open |
| HiddenPicture.hide, 1024 x 1024 | 14,069,229 | 15,225,535 | 1.09 (0.97 to 1.12) | open |
| EmergencyKey.fromPicture | 752,209 | 776,053 | 1.05 (1.02 to 1.08) | open |
| siteLabels | 0.27 | 0.28 | 1.04 (0.97 to 1.04) | equal within noise |
| KeyShare.fromBytes | 166.50 | 168.80 | 1.01 (0.97 to 1.02) | equal within noise |

**Slower than 0.0.22 by more than 3 %:** 40 rows, 20 of them without an overlap of runs.

Three causes, each tried on a scratch copy; nothing in a port or in the compiler was changed:

1. **The clearing of the vector registers at the end of every exported call** (new in 0.0.27, `__blood_export_regs_clear`). `zmm16` to `zmm31` are zeroed by 512-bit instructions, and what runs after them is slower for a while: with the clearing taken out, newLogin gains 105 ns, parseOtpauth 45, siteLabels 23, totpFromSecret 20, normalizeVaultName 9. The same instructions in their 128-bit form clear the whole register as well (0 of 1,024 bytes left, tried on this processor) and give nearly all of it back:

| Call, ns | 0.0.22 | 0.0.27 | 0.0.27, 128-bit form |
|---|--:|--:|--:|
| newLogin | 1,676 | 1,569 | 1,465 |
| totpFromSecret | 195 | 220 | 207 |
| parseOtpauth | 646 | 663 | 623 |
| siteLabels | 271 | 284 | 267 |
| normalizeVaultName | 61 | 70 | 65 |

   That form needs AVX-512VL, which the compiler's probe does not ask for today.
2. **`EntryIndex.view`:** 26 % more instructions a call. `Index.listed`, asked once or twice for each row, is no longer inlined by 0.0.27. With `@inline(always)` on it and the 128-bit form, medians of 3: by name, 1,000 logins 26.2 to 22.3 µs (0.0.22: 20.1); a search 9.7 to 7.9 (7.1); 10,000 logins at or under 0.0.22's time but for "amber" and by date, 2 % over.
3. **newLogin does work twice:** `new_login_` cleans the site, then `password_import.new_login` cleans it again and makes an id that is thrown away. Without the second time: 1,570 to 1,230 ns, 17 % fewer instructions. This one is not of 0.0.27. Its one call for random bytes (16, 0.26 µs) is not the cause: the Rust draws as many.

4. **totpFromSecret and parseOtpauth, a profile each.** The setup key's letters are decoded one by one, and `percent_decode` pushes each byte alone also where there is no `%`. `core/totp-speed.patch` (an offer, not in the port) reads eight letters at a time and copies a text up to its first `%` in one piece, into the same blocks with the same wipes. In turns, beside the arm64 runs, medians in ns: parseOtpauth 679 to 583, with the 128-bit form 567 (the Rust: about 580); totpFromSecret 224 to 214, with it 204 (the Rust: about 180). The port's own 40 tests pass with it; the differential and the memory searches: not run on it. What totpFromSecret has left over the Rust is the way into the library and out (about 27 ns, a call that refuses at once) and the writing over 1 KiB of stack (6 ns).

What is left without a cause: the two picture rows and KeyShare.fromBytes, whose ratios hardly differ between the compilers; VaultLog.deltaPartsFor (1.23 of 0.0.22), VaultLog.sketch and fingerprint, totpCode, one save's entryIndex; and why newLogin was 0.77 of the Rust on the core session's machine.

### The branch `vulti-wip/picture-speed` (pictures and core-speed): two of 89 rows are over the Rust (2026-12-31)

| Call | Rust µs | Blood µs | main / Rust | branch / Rust (runs) |
|---|--:|--:|--:|--:|
| newLogin | 0.91 | 1.18 | 1.72 | **1.30** (1.28 to 1.33): over |
| totpFromSecret | 0.19 | 0.22 | 1.22 | **1.16** (1.10 to 1.16): over, by the safety work that the coordinator decided to keep |
| parseOtpauth | 0.60 | 0.55 | 1.12 | 0.93 (0.90 to 0.93) |
| HiddenPicture.hide | 14,936,728 | 10,219,491 | 1.09 | 0.70 (0.66 to 0.71) |
| EmergencyKey.fromPicture | 820,447 | 704,129 | 1.05 | 0.85 (0.84 to 0.87) |
| siteLabels | 0.27 | 0.27 | 1.04 | 0.96 (0.96 to 1.00) |
| KeyShare.fromBytes | 169.18 | 169.56 | 1.01 | 1.00 (0.96 to 1.03): equal within noise |
| planPasswordImport, 1,000 rows | 3,328.80 | 3,238.61 | 1.00 | 0.99 (0.96 to 1.05): equal within noise |

**newLogin again, with `vulti-wip/new-login-again` 85e3dac51 taken in, closed by the coordinator.** 7 runs in turns, but on another processor (Xeon 2.10 GHz, model 207), where the Rust's newLogin takes 1.60 µs and not 0.91, for a reason I do not know: "bank.com" 0.93 to 0.70 µs, 0.44 of the Rust; "www.bank.com" 1.00 to 0.84, 0.45; "https://www.bank.com/login" 1.05 to 1.00, 0.53. On the first processor the same quarter less would make about 0.97 for "bank.com": reckoned, not measured. siteLabels and planPasswordImport lost nothing (`core/speed-runs-branch/new-login-again.txt`).

All rows: `core/speed-picture-branch.md`. The same picture bytes come out as before for the same input and chance; most memory 310 MB (309 before); a 60-times-a-second thread beside it missed no turn.

**The shorter clearing of the vector registers, measured on its own commit** (`vulti/scrub-vl` a0b4943b on the pin): 2 % faster over all rows; newLogin 1,246 to 1,216 ns, totpFromSecret 197 to 187, parseOtpauth 579 to 549, siteLabels 273 to 259. One row is slower without an overlap of runs (a device's part of a setup, 1.07; no cause found). newLogin stays over the Rust with it. It waits for the next move of the pin.

**Proof of the branch**, 759b5c6c, x86-64, both back ends: 7,121,768 cases, 0 wrong, 0 traps; residue, threads, the freed-block search and the search for pieces clean; broken copies: imports 17, list 45, slice 16, picture 14, picture_gallery 12, all caught; picture_key 12 of 13. The 13th counts the cells of a picture's middle and not of the whole, which changes the order of the search and when its budget ends, but no key in any case: a test of the port's own catches it (27b3dc97).

**Proof of its merged head**, 500221968 (with newLogin again and main 286eda071): 7,121,768 cases, 0 wrong, 0 traps; residue, threads, freed blocks and pieces clean on both back ends; imports' broken copies 22 of 22. b32fcaf20, which A takes, is that with main's build 4448 and the evidence: the same library sources (`build.sh --is-fresh`), the tests of picture, picture_gallery, picture_key, totp, sync and vault pass, `stagers.py` 89 runs and none stopped (5 bundles without their input not run), `check-evidence.py` green. arm64 of it: 7,121,768 cases, 0 wrong, 0 traps.

## 5. Constant time

A new compiler makes new code, so all of it was traced or read again (`ct/`).

**Traced** (`harness-ct/check.sh`: valgrind with the secrets marked undefined; four builds each: default processor and plain x86-64, own LLVM and clang; `ct/x64-taint.txt`, and the places of the default build in `ct/x64-<port>-default-taint.txt`):

| Port | Places in the four builds | Against the accepted list |
|---|--:|---|
| keys | 12 | the same |
| mlkem | 93 | the same |
| frost | 8 | the same |
| p256 | 72 | the same |
| p384 | 76 | the same; `branch_budget.py`: ok in all four |
| mldsa | 83 / 68 / 86 / 74 | **the same sums, other names**: `next_entries` is now inside `sample_uniform4` (8 addresses, 2/5/5/5 branches), and `sign_mu`'s 26/14 are `pack_hint` 24/12 and `sign_mu` 2. Read, each line: the rejection sampling of the public matrix, the hint of a finished signature, the accept-or-try-again test |

**Read, arm64** (no tool marks secrets there). `static_arm64.py` on the libraries of both compilers, own back end: instructions, branches, divisions, indexed accesses and selects of every function, 0.0.22 beside 0.0.27 (`ct/arm64-<port>-static.txt`, six ports). No division in either. 0.0.27 inlines less: many helpers are functions of their own now (`digit`, `fold`, `step_p`, FROST's field), and some functions have more branches. Read branch by branch, with the instructions before each (`ct/arm64-read.txt`): FROST `edwards.digit` and P-256 `digit`; ML-KEM `cbd` (1 branch before, 10 now), `encode_poly` (11, 32), `noise4` (3, 13), `decaps_internal` (8, 12); ML-DSA `vec_exceeds` (1, 9); P-384 `minv`, `step_p`. Every branch tests a length, a position, a count, a flag of a hash state or whether two addresses overlap; none tests a value loaded from a secret. (The first reading of `encode_poly`, `noise4` and `decaps_internal` had seen only the last instructions before each branch; they were read again in full on 2026-12-31, with the same answer.)

**Not checked:**
- the other arm64 functions whose counts changed: ML-DSA `pack` (12 to 59), `pack_hint` (85), `absorb4`, `keccak4`, `unpack`, `verify_any`; ML-KEM `absorb4`, `decode_poly`; the `seam.*` exports; P-256 `mul` and `mul_base` (5 to 6 each): the tables say where to look;
- arm64 built by clang; `std.crypto` branch by branch; `keys` and `xchacha` on arm64 beyond the counts;
- the ports above the primitives (seal, passkey, cosign, sshroot, unlock and the rest): their readings in `reports/crypto/` were not repeated, only `unlock`'s build-time machine-code check passed again;
- time by measurement; multiplications whose time depends on operands.

## 6. Size

The library as a shared one, its calls alone, unused parts left out, stripped (`sizes.txt`, with the command):

| | 0.0.22 | 0.0.27 | |
|---|--:|--:|--:|
| own back end | 6,205,240 | **5,355,856** | -849,384 (-13.7 %) |
| clang | 6,250,296 | 5,392,712 | -857,584 |
| of it code, own | 4,861,184 | 4,456,192 | |
| the trap's table (`.blood_blame`, and `.blood_loc` in 0.0.27) | 588,044 | 389,889 | |
| the static archive, own | 17,473,254 | 14,128,950 | |

The 0.0.22 figure is the core report's to the byte. The Rust's (8,447,976) was not built again. The harness libraries' sizes are in each `<name>.txt`.

## Downloads

| From | What | SHA-256 |
|---|---|---|
| github.com/anomalyco/blood, release v0.0.27 | `blood-0.0.27-linux-x86_64.tar.gz`, 149,756,344 bytes | `cf8ed8424b7a6bf28425c3464ba9f4d4c005bd0a3c424a14df612ece0e28878a` (its `SHA256SUMS.txt`) |
| archive.ubuntu.com, noble-updates | `qemu-user_8.2.2+ds-0ubuntu1.20_amd64.deb` | `f55e603fcebde493eab0b54acd1103df038e99399761e5ae1d9fa8f03c0db9ff` |
| archive.ubuntu.com, noble | `libc6-arm64-cross_2.39-0ubuntu8cross1_all.deb` | `76547cb8a4d7f057e23dcade45a17fc0f3d5c2fa0d3ff125bca56f7c4ecd7a07` |
| | `libc6-dev-arm64-cross_2.39-0ubuntu8cross1_all.deb` | `04c6956de42669a53e620ad04a32475ea0bd4325808c227bf5ba52498f0d3f90` |
| | `linux-libc-dev-arm64-cross_6.8.0-25.25cross1_all.deb` | `6a5a00b8ba8de66862e05493def87a5cbbb23b949601e45a5e3cbde56505cb6b` |
| static.rust-lang.org | `rust-std-1.100.1-aarch64-unknown-linux-gnu.tar.xz` (unpacked, not used: no harness ran on arm64) | `0d3133492cb063e54073458f05dc59d7ec05a944f6942f47854b6aef74b6ec26` |
| raw.githubusercontent.com/usnistgov/ACVP-Server at 3adf0837 | 14 JSON files | `vectors/acvp/SHA256SUMS` |
| crates.io, github.com/vultisig/vulti | what the lock files name | by the lock files |

Each Ubuntu package against the archive's own `Packages` index; unpacked with `dpkg-deb -x`, nothing installed. As in `reports/crypto/linux-arm64.md`, GCC's unwinder is `harness-ct/arm64/unwind.c`.

## How it ran, and what went wrong on the way

- The compiler: `blood build blood.drive.main -o blood` in the fork's checkout with the tarball's `blood` first in the path, `BLOOD_TOOLCHAIN_AUTO=0`; then `blood build --std-store`. Scripts take it with `VB_BLOOD=0.0.27`.
- **The compiler's cache grows by about 110 MB for each broken copy** (11 GB after 88). The run was stopped there and the copies run again one part at a time (`run.sh 1 <part>`, unchanged, from a second checkout), the cache removed after each part.
- I cleared the shared cache once while harnesses were building; `seal`'s Blood tests ran in that minute and passed twice.
- Two copies of the arm64 memory search ran into one folder; both were stopped and it was run again alone. The figures are of that run.
- Harness folders named `file:///Users/dev/...` were pointed at github.com/vultisig/vulti by a git setting in the environment; no manifest was changed.

## Not checked

A Mac, a real arm64 processor, Windows; the harnesses on arm64 and with clang; the freed-block search and threads on arm64; second seeds of the harnesses beyond p256, p384 and keys; the app built from these ports; `--asan`, `--ubsan`, `--guard`; the proofs and finite models of `verification/`.
