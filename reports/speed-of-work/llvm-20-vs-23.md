# LLVM 20.1 against LLVM 23.1.8: build time and what comes out

2026-12-30, 12:30 to 17:45 UTC. Asked by the coordinating session after the owner's "we can redo the proofs if upgrading
clang will mean faster builds". A measurement only: no code and no pin was changed. Nothing here is a claim about the app
beyond the numbers; no cryptographer has reviewed anything.

**Machine:** one cloud container, Linux 6.18 x86-64, Ubuntu 24.04.5, 4 cores (Intel Xeon 2.60 GHz), 15.7 GB, no swap
used. Every timed row ran alone. Wall seconds, CPU seconds (user + system of all children, `getrusage(RUSAGE_CHILDREN)`
in a small Python wrapper; `/usr/bin/time` is not installed) and peak memory (the largest resident child). One run each
unless a row says otherwise.

## The two set-ups, and how each was forced

| | "20" (as today) | "23" |
|---|---|---|
| libLLVM that Blood loads | `/usr/lib/x86_64-linux-gnu/libLLVM.so.20.1`, `libllvm20` 1:20.1.2-0ubuntu1~24.04.3, SHA-256 `4b93481b…bbf8a` | `/usr/lib/x86_64-linux-gnu/libLLVM.so.23.1`, `libllvm23`, SHA-256 `8d77932b…bc82f` |
| C compiler and link driver | `/usr/bin/clang-18`, 18.1.3 (1ubuntu1) | `/usr/bin/clang-23`, 23.1.8 |
| Linker that clang picks | LLD 18.1.3 | LLD 23.1.8 |

Three names, nothing else differs (same sources, same seeds, same scripts, same machine):

```sh
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1                                   # both
export BLOOD_RELEASE_CC=libllvm BLOOD_DEV_CC=libllvm BLOOD_TEST_CC=libllvm      # both: Blood code through libLLVM in process, as its default is
export BLOOD_CC=/usr/bin/clang-18 BLOOD_LIBLLVM=/usr/lib/x86_64-linux-gnu/libLLVM.so.20.1   # "20"
export BLOOD_CC=/usr/bin/clang-23 BLOOD_LIBLLVM=/usr/lib/x86_64-linux-gnu/libLLVM.so.23.1   # "23"
```

How Blood chooses, read in `compiler/emit/libllvm/locate.blood` and `compiler/emit/cc_digest.blood` of abfcd1d6:
`BLOOD_LIBLLVM` first, else a fixed list of paths, 23.1 before 22, 21, 20, 19, 18; the C compiler and link driver is
`BLOOD_CC`, else `clang-23` on `PATH`, else the newest `clang-NN`. With `BLOOD_CC` set, debug, test and release builds
would go to clang children, unless `BLOOD_DEV_CC`, `BLOOD_TEST_CC`, `BLOOD_RELEASE_CC` say `libllvm`; so all three are
set, in both set-ups. With LLVM 23 on the machine and none of these names, Blood takes 23 for everything by itself.

**Proof of what each run used.** The wrapper reads `/proc/*/maps` and `/proc/*/exe` every 3 s while a row runs. In every
"20" row `blood` had `libLLVM.so.20.1` mapped and the only clang and lld that ran were `/usr/lib/llvm-18/bin/`; in every
"23" row `libLLVM.so.23.1` and `/usr/lib/llvm-23/bin/`. The products say the same: `.comment` of the compilers is
`Linker: Ubuntu LLD 18.1.3` and `Linker: Ubuntu LLD 23.1.8`. And the hashes: under "20" the 0.0.27 compiler is
`a74e793878986398ff0df51862175ade960b4c284ccc881a3efe3bc2554085f6` (the recorded one) and the 0.0.25 compiler
`901550667b71c4a25b0743aa76d84d9d26749fe4d80606a19601909ff6b6fd68` (the recorded one); under "23" they are
`b80202ec578c15a8f0eb7236c1288dd2b0f270905846da5071087c46045861e3` (`blood 0.0.27 (#45def1ae)`) and
`1b2eafdb69a2595da299b2b5850f9a6194a252d7ce94e447ff24f9889ac35e82`.

## Downloads (decision 59)

`apt.llvm.org/noble`, `llvm-toolchain-noble-23`, main, amd64; the archive's `InRelease` was checked by apt against the
key `6084F3CF814B57C1CF12EFD515CF4D18AF4F7421` (from `apt.llvm.org/llvm-snapshot.gpg.key`), and each `.deb`, fetched
again with `apt-get download`, has the SHA-256 that the signed `Packages` gives. All at version
`1:23.1.8~++20261215074230+8bd1f7f0e771-1~exp1~20261215074251.108`, installed with `--no-install-recommends`:

| Package | SHA-256 of the `.deb` |
|---|---|
| `clang-23` | `352aee753982760045d204853e9aa2b954c1ea34633a5bf4a9ef0dc7e2b4efae` |
| `lld-23` | `752c76273411df0296f2bf4941bc75ec63a154ab4405c30ebb7c47215d327359` |
| `libllvm23` | `db429d708795d37738dfce574217e2d63714bc57c99380fc8ef30a86dc0f6d8b` |
| `libclang-cpp23` | `7dc57d579a41b7fb43d50702317a6d0d8d2660cb7bf315ddc44670d04043448f` |
| `libclang-common-23-dev` | `b6b1dc9b3de01e6e60ec9248fe87b2db987d55e58987fdc598c9735ebe4afd65` |
| `libclang1-23` | `16b15f00cb4df92008675aa7b18bcd7c25f7447a78e9df4eb52c42b7a0d79c4a` |
| `llvm-23-linker-tools` | `c857e5de2175dd9292ef4a6d3d5a85aa53691daf9d0a689dce50caa43255a2cb` |
| `libz3-4` 4.8.12-3.1build1 (Ubuntu, universe) | `67ceb432593fe62afbaf3bd85c73d46c66fa19433a6b58326a3248162f139b19` |

Installed files: `/usr/lib/llvm-23/bin/clang` `54e51b11…ba81b`, `/usr/lib/llvm-23/bin/lld` `843959e6…a4dcd`. On the
machine before: `/usr/lib/llvm-18/bin/clang` `8ef402d4…e3f45`, `/usr/lib/llvm-18/bin/lld` `7ad9a0e8…8ade`.
Upstream's seeds, from `github.com/anomalyco/blood/releases`: `blood-0.0.27-linux-x86_64.tar.gz`
`cf8ed8424b7a6bf28425c3464ba9f4d4c005bd0a3c424a14df612ece0e28878a`, `blood-0.0.23-linux-x86_64.tar.gz`
`22bc7b4896607dfc0d69dab91db54416b94367b81646e77d12054f682866ec9a`, both as recorded. Sources: `vultisig/blood` by
https; vulti-blood main `a75f83a7`; the Rust for the speed rows is `vultisig/vulti` `3f6bfc16`, which
`mac/differential/Cargo.lock` names, fetched by cargo (rustc 1.100.1).

## What was built

- **Compiler:** `vultisig/blood` `vulti/all-0.0.27` abfcd1d6, from upstream's 0.0.27 seed, as `reports/fork/move-0.0.27/compiler.md` says
  (a fresh worktree and an empty cache for each LLVM).
- **Core library:** vulti-blood main `a75f83a7`, `mac/blood-ffi/build.sh` with `VB_BLOOD=0.0.27`: it builds on 0.0.27 as main stands.
- **The app does not build on 0.0.27 as main stands.** `blood/ui_app/workspace.sh` knows no toolkit for 0.0.27. With `UI_REV` set to the
  head of `vulti/ui-0.0.27` (2a180688, which stands on abfcd1d6; `release/pins` names c17aed84, which does not) the workspace is made and
  `blood build app.main` stops at once with 2 errors: `ui.app.Size is not bound` (`app/main.blood:175`, `app/screens/d_menus.blood:53`).
  With c17aed84 `workspace.sh` itself fails (`origin.patch`: 1 of 5 hunks). Nothing was changed to get further.
- **So the app's rows are the fallback:** fork 0.0.25 f81cf33e from the 0.0.23 seed by `reports/fork/fork-0.0.25/setup.sh`
  (`--dev`, `BLOOD_JOBS=3`), toolkit f29d7ce1 with its own std store, main `a75f83a7`. The 0.0.27 rows use Blood's own choice of jobs.

## Build time

Wall s / CPU s / peak MB. "23 : 20" is of wall time.

| Step | LLVM 20.1 + clang 18 | LLVM 23.1.8 + clang 23 | 23 : 20 |
|---|--:|--:|--:|
| **On 0.0.27** | | | |
| Compiler from upstream's seed, `--release` | 488 / 1,831 / 8,289 | 440 / 1,637 / 8,412 | 0.90 |
| Its std store, 3 runs | 59, 48, 56 / 190, 157, 187 / 1,405 | 66, 50, 54 / 217, 165, 183 / 1,449 | 0.97 (medians) |
| Toolkit's std store (2a180688) | 86 / 289 / 1,447 | 75 / 247 / 1,373 | 0.87, one run; the "20" run was the first after the checkout |
| Core library, x86-64, release, 4 runs | 54, 60, 57, 52 / 181 to 203 / 793 | 60, 71, 44, 56 / 139 to 244 / 772 | 1.03 (means) |
| Core library, `--target linux-arm64` | 83 / 278 / 1,360 | 90 / 292 / 1,342 | 1.08 |
| The fork's tests of what we carry: 25 files, 909 tests, built and run | 407 / 1,250 / 9,932 | 432 / 1,351 / 9,646 | 1.06 |
| Toolkit frame benchmark, release | 24 / 67 / 1,097 | 25 / 72 / 1,100 | 1.04 |
| **On 0.0.25 (the app)** | | | |
| Compiler from the 0.0.23 seed, `--dev` | 317 / 863 / 8,107 | 367 / 1,002 / 8,002 | 1.16 |
| Its std store | 184 / 425 / 1,437 | 203 / 475 / 1,424 | 1.10 |
| Toolkit's std store (f29d7ce1) | 166 / 381 / 1,361 | 179 / 413 / 1,392 | 1.08 |
| App, debug, nothing cached | 556 / 1,490 / 2,955 | 563 / 1,545 / 2,918 | 1.01 |
| The same again, nothing touched | 24 / 47 / 1,594 | 27 / 54 / 1,599 | 1.11 |
| After one line changed in `app/state.blood` | 42 / 80 / 2,529 | 44 / 84 / 2,572 | 1.04 |
| `blood test app --skip-tag slow`, first time after the build | 2,004 / 5,660 / 7,444 | 2,098 / 6,010 / 7,500 | 1.05 |
| Three tests alone, the test program there (`-k`, 3 names) | 328 / 887 / 2,649 | 340 / 887 / 2,693 | 1.04 |
| Linux release app, `linux/ui_shell/build.sh` (x86-64-v2; with the two helpers and their 17 tests) | 659 / 1,768 / 3,510 | 654 / 1,731 / 3,576; again 685 / 1,780 / 3,505 | 0.99 |
| App, `--release --target linux-arm64`: all Blood code compiled, then the link fails (below) | 506 / 1,379 / 2,903 | 610 / 1,605 / 3,037 | 1.21 |

- The second release build under 20 (783 s) is left out: four small builds of mine ran beside it.
- **Spread.** The same step run again differs by tens of percent here (std store 48 to 59 s under 20, core 44 to 71 s under 23). A
  single row is good to 10 or 20% at best. One step is faster on 23 by 10% (the compiler's own release build, one run); every debug step is level or slower by
  1 to 16%; the release steps are level, but for the arm64 one (one run).
- **Fast tests:** 782 picked both times (main has more than the 771 of `README.md`). Under 20: **780 pass, 2 fail**; under 23:
  **779 pass, 3 fail**. Every failure is `case timed out after 30000 ms`: `adding_tests` "a vault on two devices gets its third…"
  and `full_disk_tests` "a save that hangs at any of its files…" under both, `scan_asks_tests` "Export and Add device say it before
  they lock…" under 23 only. The three alone: 2 pass and `full_disk_tests` times out, **the same under 20 and under 23**.
- **These debug figures are about twice `README.md`'s** (cold build 556 s for 275 s, tests 2,004 s for 782 s), under both LLVMs,
  with the same compiler bytes. One control, the cold build under 20 without `BLOOD_CC` and the three `…_CC` names (so that clang 23
  links): 460 s / 1,229 CPU s. So the names are not the whole of it; the rest was not found. It does not touch the comparison.

## What comes out

| | LLVM 20.1 | LLVM 23.1.8 | 23 : 20 |
|---|--:|--:|--:|
| Core `libvulti_blood.a`, x86-64 (file; code) | 14,142,942; 5,578,218 | 14,075,142; 5,576,612 | 0.995; 1.000 |
| Core, arm64 (file; code) | 13,869,798; 4,722,489 | 13,752,102; 4,685,226 | 0.992; 0.992 |
| Compiler 0.0.27 | 51,363,808 | 51,342,144 | 1.000 |
| Linux release app `vulti-blood`, x86-64-v2 | 16,054,016 | 16,031,576 | 0.999 |
| `vulti-mcp`; `vulti-native-host` (`--opt z`) | 148,144; 125,848 | 148,088; 125,840 | 1.000 |
| App, debug | 14,630,824 | 14,347,776 | 0.981 |
| App for arm64, release: code of the 278 objects before the link | 14,193,371 | 14,078,074 | 0.992 |
| Toolkit frame benchmark (0.0.27 toolkit), release, x86-64-v3 (file; code) | 2,058,416; 2,053,734 | 1,630,576; 1,625,863 | **0.79** |
| The same for x86-64-v2 | 1,639,800 | 1,618,192 | 0.987 |

- The app and its helpers come out of the build without symbols (`strip` takes 0 to 8 bytes more), so "stripped" and "not" are one
  figure. A build with `--symbols` was not made.
- **The one large difference:** at Blood's default processor level (x86-64-v3) libLLVM 20 makes the toolkit's code a quarter larger
  than at v2; libLLVM 23 does not. It is the code generator, not the linker: libLLVM 20 with lld 23 gives 2,057,504 bytes, libLLVM 23
  with lld 18 gives 1,631,488 (so an older lld is not refused in that case). The Linux app is built for v2, where the two are 1.3% apart; the core at v3 is the same size under both.
  Which functions grow was not looked into.
- **arm64** is size only, cross-built with `--target linux-arm64`. The core builds. The app's Blood code compiles and its link fails
  under both for want of arm64 C headers on this machine (`wayland_stubs.c`: `bits/libc-header-start.h`), so the figure is of the
  objects.

### The core's speed against the Rust

`mac/differential/speed.sh` on the two x86-64 core libraries (0.0.27), 89 rows, two runs for each in turns (20, 23, 20, 23), one
Rust build (`vulti` 3f6bfc16, rustc 1.100.1, whose own LLVM is 23.1).

| | LLVM 20.1 | LLVM 23.1.8 |
|---|---|---|
| Rows where Blood is slower than the Rust, run 1; run 2 | 7; 4 | 5; 3 |
| Which, in every run | `parseOtpauth` 1.08 to 1.12, `newLogin` 1.65 to 1.85, `totpFromSecret` 1.07 to 1.25 | `parseOtpauth` 1.03 to 1.06, `newLogin` 1.75 to 1.78, `totpFromSecret` 1.16 to 1.25 |
| Which, in some runs | `planPasswordImport, 1,000 rows` 1.04, 1.13; `siteLabels` 1.02; `KeyShare.fromBytes` 1.02; `HiddenPicture.hide` 1.05 | `planPasswordImport, 1,000 rows` 1.06; `HiddenPicture.hide` 1.00 |

- Blood's time over the Rust's in the same run, 23 against 20, over the 89 rows: **geometric mean 0.996**; 22 rows better by 5% or
  more on 23, 19 worse by 5% or more. Two runs of the same library differ by 8% in the median row (largest 66% and 77%). **No
  difference in speed can be told.**
- Not understood: in both pairs the absolute times of the programme linked with the 23 library were about 10% higher, for the Rust's
  rows (1.11) as for Blood's (1.10). The Rust code is the same in both; the machine's drift, or something the library does to the
  whole process, was not told apart.

### Frames and start

- The Linux app was **not** started: this machine has no compositor, no Vulkan driver and no `wgpu-native`, and none was fetched.
  No start time and no frame time of the app.
- In its place, the toolkit's own frame benchmark (`tools/ui-frames`, 0.0.27 toolkit 2a180688, release, `--windowless all`: the work
  of the toolkit for a frame, nothing of a display): five runs of each in turns, 17 scenes,
  median work for a frame 0.002 to 0.2 ms. 23 against 20, by the medians: **geometric mean 0.99**; 3 scenes faster by 10% or more
  (`type` 0.81, `glass` 0.86, `spin`), 2 slower (`wheel1000` 1.37, `push` 1.26), each inside the spread of its five runs. No frame
  over 8.3 ms under either. No difference can be told.

## The same bytes twice

| | LLVM 20.1 | LLVM 23.1.8 |
|---|---|---|
| Core library, release, x86-64: 4 builds, each in a new folder with a new cache | 4 times `760a8eb3…5866a` | 4 times `b0396e2f…83f66` |
| Linux release app, 2 builds, new folder and new cache each | `vulti-blood` `6b14bdfb…28921` twice; both helpers the same twice | `vulti-blood` `2f374cfe…ac3a1` twice; both helpers the same twice |
| 0.0.27 compiler | `a74e7938…85f6`, as three other sessions got | one build |
| 0.0.25 compiler | `90155066…fd68`, as recorded | `1b2eafdb…5e82`, as recorded for "lld 23.1.8" |

The core for arm64, the debug app, the std stores and the frame benchmark were built once each.

## What speaks for or against 23 besides time

- **The fork's tests of what we carry**, on the 0.0.27 compiler built under each LLVM: 25 of the 54 test files that differ from
  upstream's: `emit_bir`, `secret_flow`, `scrub_e2e`, `trap_wipe_e2e`, `link_policy`, `elf_archive`, `cc`, `direct`, `emit_ir`,
  `libllvm`, `export_regs_clear`, `llvm_scrub`, `llvm_simd`, `llvm_simd_dot`, `llvm_simd_overflow`, `llvm_trap_wipe`, `llvm_unit`,
  `view_abi`, `abi_bridge`, `ar_write`, `aes`, `ct`, `slab`, `rt/trap_wipe`, `rt/wiping`. **905 of 909 pass under 23, and 905 of 909 under 20: the same
  four fail.** Two want clang 23's address sanitizer library, which the minimal install here lacks (`libclang_rt.asan.a`); the other
  two are asserts at `link_policy_tests.blood:1550` ("lto_mode_for_override and pgo_mode_or_env beat env vars…") and
  `cc_tests.blood:8580` ("…refuse a Clang lacking wasm32…"), not looked into further; `BLOOD_RELEASE_CC` being set is a likely
  reason for the first. The other 29 files and the rest of the suite were not run.
- **Masks and carries as branches** (`reports/fork/mask-branches/lib.blood`, `--release --emit cdylib --lto off`; conditional jumps
  in `loop_mask` / `carry_chain`, and in the two with `black_box`): libLLVM 20: 9 / 8 and 9 / 8; libLLVM 23: 9 / 8 and 9 / 8;
  clang 18: 10 / 9 and 10 / 9; clang 23: 9 / 8 and 9 / 8. No jump more under 23, and none more without `black_box` than with it.
  (The counts are higher than in `mask-branches.md`; probably because each entry now also clears registers: not looked into.)
- **Upstream's pair-loop miscompile** (`checks/miscompile/repro/run.sh`): all 18 lines `true` under each, both back ends, `--dev`,
  `--release --opt 0`, `--release`.
- **Conditional jumps in the whole core library**, function by function, 20 to 23: 93,148 to 92,667 in all; of 7,618 functions in
  both, 477 have more and 464 fewer. Among the 942 with a cryptographic name: 43 more, 67 fewer; the largest are
  `seal3.HybridPublic.same` 3 to 19, `seal.open_with_x` 11 to 21, `pqid.mldsa.pack_bits` 4 to 11, `seal3.mlkem.encode_bits` 4 to 11,
  `pqid.mldsa.eta_block` 13 to 17. `encode_bits` was read: its loop is unrolled by four and the new jumps compare counters and
  lengths. The others were **not** read. This is a count; what a jump depends on is the constant-time reading's to say, and that
  reading is of the machine code of one LLVM: on 23 it has to be made again, with the proofs.
- `checks/miscompile/arm64_code.sh`, `harness-ct` (valgrind) and the differential runs against the Rust were not run.

## By the coordinator's rule

"If 23 is faster to build by 10% or more, or its code is faster or smaller, switch."

- **Faster to build by 10%:** no. One step reaches 10% (the compiler's own release build, one run); the debug steps, which are
  most of the gate, are level or 1 to 16% slower.
- **Faster code:** no difference measured.
- **Smaller code:** by 0 to 2% for everything that ships; by 21% for toolkit code at x86-64-v3, which the benchmark has and the
  Linux app (v2) has not.
- **Against 23:** nothing found: the same tests pass and fail, the same bytes come out twice where tried, no miscompile, no mask
  turned into a branch in the cases tried.

Since the toolkit's C needs clang 23 anyway, the choice is between two toolchains on every machine and one; these numbers give no
reason of speed for either.

## Not run

`scripts/build-blood.sh` (the ports as shared libraries); the app on 0.0.27 (it does not build); a `--symbols` build; the app's
start and frame times; arm64 beyond size, and no arm64 link of the app; macOS, Windows, Android, wasm; the clang back end
(`BLOOD_RELEASE_CC=clang`) but for the two small cases above; LTO and PGO builds; `push.sh`, `slow.sh` and the lists of broken
copies; the compiler's whole suite; the differential, memory and constant-time runs of the re-proof. Logs and binaries were on the
session's machine and are not kept.

## The wrapper

```python
import sys, time, resource, subprocess
t0 = time.monotonic(); rc = subprocess.call(sys.argv[2:])
r = resource.getrusage(resource.RUSAGE_CHILDREN)
print(sys.argv[1], round(time.monotonic() - t0, 1), round(r.ru_utime + r.ru_stime, 1), r.ru_maxrss // 1024, rc)
```

and beside it a thread that lists, every 3 s, each process's `libLLVM` mapping and each running `clang` and `lld`.

## Added 18:50 UTC: the newer compiler, 84a96f9c9

The parent's word that the compiler to measure is `vulti/all-0.0.27` at 84a96f9c9 reached this session after the report. By then
the coordinator had decided to stay on libLLVM 20.1 with clang 18 for this pin; these rows are for the next one. Same method.

| | LLVM 20.1 | LLVM 23.1.8 | 23 : 20 |
|---|--:|--:|--:|
| Compiler from upstream's seed, `--release` (wall / CPU / peak) | 513 / 1,927 / 8,494 | 416 / 1,548 / 8,345 | 0.81 |
| Its SHA-256 | `cef42de1d259ad7e0f0ea1307dfbc2cf66125f96c1ca9426fe3ea2e7a12ca923`, as the fork session gives | `eaae99ec185aad22e8c0fce00978ceb36dc303b7117a664eed01a3b0df1ea47d` (`#87740b19`) | |
| Its std store | 55 / 182 / 1,419 | 52 / 171 / 1,400 | 0.94 |
| Core library, x86-64, release | 51 / 167 / 786 | 54 / 183 / 759 | 1.07 |
| Core, bytes (code) | 14,142,942 (5,578,218), `5bd57560…` | 14,075,142 (5,576,612), `45df5ccb…` | 0.995 |
| Speed: rows of 89 where Blood is slower than the Rust, run 1; run 2 | 7; 7 | 6; 5 | |

- The compiler's own release build is the one step that is faster on 23 both times it was tried: 0.90 and 0.81.
- **Speed against the Rust,** two runs of each in turns: Blood over Rust in the same run, 23 against 20, **geometric mean 1.005**;
  13 rows better by 5% or more on 23, 17 worse. Under 5%, so nothing to note for the next pin. Always over 1: `parseOtpauth`
  (1.13, 1.14 under 20; 1.06 under 23), `newLogin` (1.64 to 1.76), `totpFromSecret` (1.20 to 1.24),
  `planPasswordImport, 1,000 rows` (1.03 to 1.12).
- **Seen again, and now in four pairs of runs out of four:** the whole programme is slower in absolute time with the 23 library
  linked in, the Rust's rows too (1.08 here, 1.11 above), though the Rust code is the same bytes. Not explained; it looks like
  something the library does to the process, or the placing of the code, not the order of the runs alone. Whoever moves to 23
  should look at it first.
- **For the fork session, a moved root on 0.0.27** (the core's package, 182 files, release static library, LLVM 20): first build
  56 s / 211 CPU s; again, nothing touched, 0.0 s; then `mv ws ws.x; mkdir ws; mv ws.x/* ws/` and built again: **8.4 s / 22 CPU s**,
  the same bytes. So on 0.0.27 a new root folder keeps most of the cache. Not tried with the app, which does not build on 0.0.27.
- Not done: the clang back end beside libLLVM under one LLVM; the app on 0.0.27 with the Linux session's renames; the carried
  tests on 84a96f9c9 (they ran on abfcd1d6).
