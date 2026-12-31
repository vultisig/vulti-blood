# The compiler on 0.0.27

2026-12-30, on Linux x86-64. **One compiler for every platform: branch `vulti/targets-0.0.27` of `vultisig/blood`, head 565f42c7.** It is `vulti/all-0.0.27` at 84a96f9c and the targets (`targets.md`) in one. Nothing ships; no cryptographer has reviewed it.
**The compiler builds, and the tests of everything we carry pass. Nothing of the app or the core is re-proved on it, so no pin may move yet.** What we carry: `../carried-0.0.27.md`.

## How it was built

- Merge b44d6799: parents 4b2da821f (ours) and the tag `v0.0.27` (635fdfc3). Upstream's two release tags do not descend from each other, so the tree of `v0.0.25` was taken as the common base; git's own choice gives 171 conflicts in place of 37. 907a2307 after it changes tests only.
- Seed: upstream's `blood-0.0.27-linux-x86_64.tar.gz`, SHA-256 `cf8ed8424b7a6bf28425c3464ba9f4d4c005bd0a3c424a14df612ece0e28878a`, the same as in the release's `SHA256SUMS.txt`.
- `blood build blood.drive.main` (Release) with that seed, 8 minutes and about 7.7 GB of memory. Then its own std store.
- **The compiler to use, from 565f42c7:** 51,366,240 bytes, SHA-256 `f77f9ca7f8b27d60757b2b9268a34e229b819e658cc873dbdb2f5792b49b712b`, `blood 0.0.27 (#a0f86f39)`. Built alike by four sessions. It takes the place of `eb60a19b…538f` (0dda65b3, built alike by four sessions), `cef42de1…a923` (84a96f9c), `a74e7938…85f6` (abfcd1d6), `ac131dc7…baf4` (f26e8fb6) and `8f7c8837…e49d9` (b44d6799).
- **565f42c7 mends one fault of ours in 0dda65b3.** std asks the CPU it was built for through `cpu_has`, and the check before compile-time evaluation refused every `cpu_has`, so a `const` whose code can reach `std.os.host_cpu` did not compile. A refusal, never wrong code. The check now passes a mask that is a constant fact of the target; probes of the running CPU stay refused. 3 lines in `comptime/nondet.blood`, one name made public, one test; std and the making of code are untouched. The core's bytes stay the same on every target: the last section of "The whole suite".
- Why this branch: `vulti/all-0.0.27` has no `android-x64`, so that platform would need a second compiler. The targets change 33 files (+419, −58), 253 lines of them outside tests, all read. What reaches the targets that were there before: std answers the CPU it was built for as a constant; the Apple app targets read a directory with the public `getattrlistbulk`; code that asks `cpu_has` is kept per target.
- 84a96f9c built its own tree again: 50,915,808 bytes, `55c0016b…9086`. The two differ, since the first is upstream's machine code for our source and the second is ours. Whether a third build equals the second was not tried.

**The std store is the compiler's, for everything built with it:** `blood build --std-store` in the tree of 565f42c7, never in the toolkit's. The toolkit (7877893d) has no std of its own; the one in its tree is the fork's at abfcd1d6, where it was cut, without the 14 files changed since (the wait inside an export frame, the target's processor as a constant, folders on Apple app systems).
Its digest, with the three names of the recipe set: `77a32e766a34457d50abc3d8ebf4ed95f9271d0442a1abac25f447b40684e7b7`, 41 files, by `(cd STORE && find . -type f | LC_ALL=C sort | xargs sha256sum | sha256sum)`; the release session's build, and here twice, in two folders. The toolkit's tree gives `9adef10b…affa8` (the release session): not that one.

## The recipe that gives this compiler on every machine

Ubuntu 24.04, x86-64, with `clang-18` and `lld-18` 1:18.1.3-1ubuntu1 and `libllvm20` 1:20.1.2-0ubuntu1~24.04.3 (`libLLVM.so.20.1`, SHA-256 `4b93481bd1c9d42c0951275dd275d4a9d30db78c309ae2cc0405669bc6dbbf8a`). clang 23, lld 23 and libllvm23 may be installed beside them.
**And `libgcc-13-dev` 13.3.0-6ubuntu2~24.04.2, with no newer gcc on the machine:** clang links the start files of the newest gcc it finds. Where there is a newer one (GitHub's `ubuntu-24.04` has gcc 14), `BLOOD_CC` is a program of two lines, `#!/bin/sh` and `exec /usr/bin/clang-18 --gcc-install-dir=/usr/lib/gcc/x86_64-linux-gnu/13 "$@"`; the speed-of-work session got the pin's bytes with it there and on its own machine.

```sh
git worktree add --detach FRESH 565f42c7b     # a new checkout, never one that was built in
cd FRESH
unset BLOOD_STD_STORE BLOOD_DB BLOOD_CPU BLOOD_LTO
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_CACHE_DIR=EMPTY \
  BLOOD_CC=/usr/bin/clang-18 BLOOD_RELEASE_CC=libllvm \
  BLOOD_LIBLLVM=/usr/lib/x86_64-linux-gnu/libLLVM.so.20.1
SEED/blood build --release blood.drive.main -o OUT   # SEED: upstream's own 0.0.27
sha256sum OUT     # f77f9ca7f8b27d60757b2b9268a34e229b819e658cc873dbdb2f5792b49b712b
```

Tried on abfcd1d6 with clang 23 and lld 23 first in `PATH`: its hash, `a74e7938…85f6`. Without the three names and without LLVM 23 on the machine it comes out too, in four builds by three sessions.

What moves the bytes, each seen on abfcd1d6:

| What differs | Code (`.text`) | `#` of `--version` | SHA-256 |
|---|---|---|---|
| nothing | `78b5c2cb` | `3f410313` | `a74e7938` |
| lld 23.1.8 in place of 18.1.3 | the same | the same | `0285ca63` |
| lld 23.1.8 and libLLVM 18.1.3 in place of 20.1.2 | **another** (`1acba7cf`) | `2f535f3a` | `cfcfd93a` |
| `BLOOD_RELEASE_CC=clang`, clang 18.1.3 in place of libLLVM (the wasm session, on f26e8fb6, where the recipe gives `ac131dc7` and `101b7abd`) | not compared | `c799d64d` | `b53437c7` |
| a used cache and an old store in the tree (the toolkit session's) | the same | `423322bb` | `4824c93f` |
| on 565f42c7, `f77f9ca7`: `libgcc-14-dev` 14.2.0-4ubuntu2~24.04.2 in place of `libgcc-13-dev` | **the same** (`7ed30d8b`) | the same | `1d100eba` |
| the same with 14.2.0-4ubuntu2~24.04.1 (the speed-of-work session, GitHub's image, twice) | not compared | the same | `67aface4` |

- gcc's version stands in the file (`.comment`), so another revision of the same package is another hash, by that alone. The first of the two was built here to see what else moves: 5 bytes of 51,366,240, all in `.comment`. So such a compiler is the pin in everything but its name, and only the hash refuses it. **What this compiler links for Linux, the app among it, takes gcc's start files in the same way;** a static library, as the core is, is not linked and has none.
- Blood takes the newest libLLVM and lld it finds, 23 before all others. `BLOOD_LD` and `COMPILER_PATH` did not change that here; with clang 23 first in `PATH` it drives the link, and an older lld is then refused. So the C compiler is named.
- **Not the CPU:** code is built for `x86-64-v3` whatever the machine has, unless `BLOOD_CPU` says otherwise. Machines with two different Xeons gave one hash (`8f7c8837…`, of b44d6799).
- The `#` is a digest of the compiler's own units and types and of the LLVM it was built with, of no time or path. How an old store or cache moves it was not looked into; it is upstream's code and stays as it is.
- The 0.0.25 compiler `1b2eafdb…` in place of `90155066…` is lld 23.1.8 too (its `.comment` says so, and `../fork-0.0.25/res-D3/README.md`).
- **It holds for what the compiler builds as well.** An app or a core built with another libLLVM or clang is other machine code, so counts, sizes and the constant-time reading are true for the versions they were made with. A release build must name them.

## Tests of what we carry

34 files: the 33 test files that differ from upstream's, and `cfg/emit_bir_tests`. **All pass.** By name: `scrub_e2e`, `llvm_scrub`, `trap_wipe_e2e`, `llvm_trap_wipe`, `rt/trap_wipe`, `secret_flow` (32 tests), `ct`, `aes`, `slab`, `elf_archive`, `ar_write`, `link_policy`, `emit_ir`, `llvm_simd` (45).

On the first run 5 files failed on numbers the merge moves (wire version, golden hashes, sizes, count of diagnostic codes), and 7 for want of clang 23, which upstream's tests ask for by name. `cfg/emit_bir_tests` was in both groups. With clang 23 those 7 pass whole.
Clang 23.1.8 is from `apt.llvm.org/noble`, main, `1:23.1.8~++20261215074230+8bd1f7f0e771`, each package checked against the archive's `Packages`; `clang-23` is `352aee753982760045d204853e9aa2b954c1ea34633a5bf4a9ef0dc7e2b4efae`. Only the tests use it. The clang back end was not built or measured with it.

## `std.mem.wiping`

Written by another session on `vulti/wiping-0.0.27`, read by this one against `std/rt/buf`, `str` and `sync`. Reading found one fault, mended in c4eab259: under `BLOOD_RT_GUARD=1`, when the guard's pages run out, a box was wiped past its end (the program died with "double free or corruption"). Its author's figures: nine broken copies, all caught; with it off, times within 1% and no other instructions in any fast path; a 4,000-byte value directly in a `Shared` is not wiped, a `Vec` in one is.
After a trap that an `@export` turns into an error, the thread goes on wiping until it ends: 2 to 12 times slower per allocation. Not run on arm64, macOS or Windows.

## Registers cleared when a call leaves the library

The Wear OS session measured on arm64 that pieces of a password stay in vector registers after a core call, and that the next variadic C function saves them to the stack, after our wipes. From 249d5dfa each public entry of a `cdylib` or `staticlib` calls one runtime function, `__blood_export_regs_clear`, last before it returns, after a refused call too.
It is not in `__blood_export_leave`, since leaf entries never call that and a refused call jumps past it.

- **Cleared:** arm64 `x0` to `x17`, `v0` to `v7`, `v16` to `v31`, the upper halves of `v8` to `v15`. x86-64: the general registers a call may destroy, `ymm0` to `ymm15`, and on a CPU with AVX-512 `zmm16` to `zmm31` and the eight masks. On Windows x64 the low halves of `xmm6` to `xmm15` are the caller's and stay.
- **Red before, on x86-64 Linux:** a library with five kinds of entry (leaf, may trap, trapped, with a frame, `f64`), registers filled first: 17 to 22 not zero after each at AVX-512 width. **After: 0 in all**, at AVX-512, AVX and SSE width, with the built-in back end, with clang, and with clang and ThinLTO; every result right.
- **arm64:** the function alone, built by clang 18 and run under qemu: 13 registers not zero without it, 0 with it. A whole library on an arm64 device was not run here; the Wear OS session's probe is to be repeated.
- **Another session's probe:** the Apple Watch session built this commit itself and got the same bytes (SHA-256 above). A seed was in `ymm8` or `ymm3` after 456 of 12,032 calls before, after 0 of 7,597 and 0 of 7,589 now; x86-64 only (`watch.md`, on `vulti-wip/watch-phone`).
- **Cost:** 51 instructions and the call on arm64. On x86-64 about 3 ns a call (leaf 2.2 to 5.2 ns, one that may trap 11.7 to 14.7), on a busy machine.
- **Constant time:** the new code reads no register before it clears it, and branches only on which CPU it runs on.
- **Not covered:** Blood calling Blood, as inside the app, where there is no public entry between; a closure handed to C as a callback, a `signal_safe` entry, calls out of the library to C while it works, SVE beyond `v0` to `v31`, 32-bit arm (not on this branch).

### A fault of our own `@scrub` on Windows x64, mended in the same commit

Its wrapper zeroed `xmm6` to `xmm15` and did not save them, but on Windows they belong to the caller: a caller with a number in one across a `@scrub` call got zero back. It has been so on every branch of ours with `@scrub`. Found by reading, seen in the machine code. Now only their upper halves are cleared; a test runs it. Whether anything of ours was hit was not looked into.

## A waiting thread of a library sleeps

84a96f9c. The Android session found that a thread which waits on a channel in a `scope` is woken every 20 ms for ever when it runs in a library. It is upstream's, on its plain 0.0.27 too, and it was not channels alone. Voluntary context switches of the whole process in 2 s, a `cdylib` on Linux x86-64:

| one task waits on | plain 0.0.27 | ours now |
|---|---|---|
| nothing (the sleep alone) | 6 | 6 |
| a channel | 107 | 7 |
| a channel, with a limit of time | 106 | 7 |
| a flag | 106 | 6 |
| a poll queue | 106 | 8 |

These waits went in slices because a trap would skip the `defer` that unlinks the wait node. Upstream has since built that unlinking into the trap path, and `CancelToken.wait` uses it; these three do now as well. Two new tests count the wakings (15 in 300 ms before, fewer than 6 now), and two old ones that asked for the slices were changed. 152 tests of channels, flags and poll queues pass.
**Still sliced:** a socket wait in a scope inside a library looks at its scope every 20 to 250 ms (rising), and io_uring; both keep a wake channel per thread that a trap could leave open. Not run on arm64, macOS or Windows. Draft for upstream: `../upstream-issues-0.0.23/20-export-frame-wait-slices.md`.

## android-arm64 is built for API 31

abfcd1d6. Below API 29 clang reads each thread-local through a call (checked: 2 calls for 2 variables at 28, none at 31). `android28` to `android30` are refused as names now.

## std

All of std's test files on f26e8fb6, compiled by the compiler from b44d6799: **5,664 tests, 0 failures**, and the 6 of `std.mem.wiping`. One file holds no tests of its own (`json_derive_orphan_fixture_tests`).

## A store (`BLOOD_DB`) belongs to one path

Found by the speed-of-work session on 0.0.23: a store made in one folder and given to a workspace in another prints one warning, then builds the **first** folder's sources, exit 0, and its tests are green. Tried here with two folders of one program each, `build`, `run`, `test` and `check`:

| Compiler | In the second folder |
|---|---|
| 0.0.23, our 0.0.25 | a warning, exit 0, the first folder's program |
| plain 0.0.27 | refused, exit 2, nothing built |
| plain 0.0.27, the first folder gone | the second folder's program (`run` only) |

Upstream mended it (its notes for 0.0.26 say so) and its development branch of today still has the refusal in its source, so there is nothing to report. **Until a pin leaves 0.0.23 or 0.0.25, name a store after its folder.**

## The whole suite

**On 0dda65b3 (`eb60a19b`), all 1,296 test files under `compiler`, Linux x86-64, 30 December: 19,539 tests, 19,523 passed, 16 failed; 6 are counted as skipped. No failure is ours.** It ran in 84 batches; what failed was run once more in its batch, then file by file.

15 of the 16 fail on upstream's own 0.0.27 as well, on the same machine, by the same names:

| Test file | Failed |
|---|---|
| `drive/build/multi_target_tests` (the umask test) | 1 |
| `drive/session/stat_cache_tests` | 1 |
| `drive/skill_drift_tests` | 1 |
| `drive/std_sysroot/startup_tests` | 1 |
| `drive/test_run/verdicts_tests` | 2 |
| `drive_core/toolchain/host_tool_tests`, `lld_tests` | 1 and 1 |
| `drive_core/toolchain/manage_tests` | 2 |
| `emit/darwin_shim_tests`, `emit/musl_c_sources_tests` | 1 and 1 |
| `emit/native_probe_tests` | 2 |
| `resolve/expr_chain_tests` (its stack overflows, signal 11) | 1 |

Why they fail here was not looked into; the machine runs as root, which would explain those that expect a file to be refused. **What they test is therefore not shown on this machine, for upstream's compiler or for ours.**
The 16th, "fetched package default calls reaching std.os.current_pid are refused…", passed its limit of 300 s twice inside its batch and passes when its file runs alone (325 s for the file; upstream's compiler 339 s, 226 of them for this test).

**All of std on 0dda65b3: 294 test files, 5,662 tests, 5,661 passed, 0 failed, 10 skipped, and 2 files refused.** `json_derive_orphan_fixture_tests` has no test of its own to run, and plain 0.0.27 says the same. `sys/thread_tests` was our fault, above; on 565f42c7 it passes.

**On 565f42c7 (`f77f9ca7`), the compiler to be pinned, 30 December:**

- **The whole suite: 1,296 files, 19,540 tests, 0 refused, 6 counted as skipped. The first pass: 19,523 passed, 17 failed.** 15 are those of the table, which fail on plain 0.0.27 by the same names. The other two:
  - "fetched package default calls…" passed its limit of 300 s again, twice, and passes alone with a limit of 900 s (368 s with the compiling).
  - `dev_x64/channel_tests`, "a supervisor is not born with its first client's ignored or blocked signals", failed once and passed on the next run of its batch. The line gives a process 2 s to be gone. Run alone afterwards: 15 of 15 on ours, 15 of 15 on plain 0.0.27. The branch changes nothing in `dev_x64`. A busy machine is the likely reason; the failure was not made to happen again, so that is not shown.
- **All of std: 294 files, 5,662 tests, all passed, 10 counted as skipped, 1 file refused:** `json_derive_orphan_fixture_tests`, which has no test to run.
- **The core gives the same bytes as with `eb60a19b`,** so what was counted on the core with that one holds for this one. `mac/blood-ffi` at 27a30737 with the two test folders of `targets.md`, built by both compilers in the same folder with a cache of its own each: the libraries for `linux-x64` (`3c6dd0adde16db99`) and `linux-arm64` (`4f4b3a9cbc8b7ddd`), the hashes `targets.md` has; and the IR, every file, for 13 targets: Linux, Android and Windows on both processors, `macos-arm64`, iOS and watchOS with their simulators, both wasm. An empty folder stood in for the SDKs of iOS and watchOS. For the 11 targets without a library here it is the IR that is the same; the objects were not made. The app and its screens were not compared. **The targets session made the same comparison on its own machine, with the core at 6cee705a: the same bytes on its 12 targets** (all but `macos-arm64`), there as libraries for Linux, Android and Windows on both processors, and as IR and clang 18's objects for iOS, watchOS and wasm.

Not run: this suite on arm64, macOS or Windows.

Earlier runs. On 84a96f9c 29 batches had run when the branch changed. 81 cases of packages failed there because the script that runs the suite set `BLOOD_OFFLINE=1`, and they fetch from Git folders on the same machine; without it they pass, as they do in the count above. On abfcd1d6 25 batches of 84 had run when the commit changed, with one failure, the umask test below. The 24 test files that 249d5dfa and abfcd1d6 touch: 739 tests, 736 passed, 1 skipped (Windows only), 3 failed, of which one was an old expectation, mended and run again, and two fail on plain 0.0.27 too (`emit/cc_tests`: "C23 #embed guards…", "external allow_ffi c_sources confinement…").
An earlier run on f26e8fb6 was stopped at batch 25 of 84 when the commit changed. It saw `drive/build/multi_target_tests`, "blood run under any umask", fail, as it does on plain 0.0.27 (the machine runs as root, a likely reason, not looked into), and one test pass its time limit of 300 s.
clang 23 here needs Ubuntu's `libz3-4` 4.8.12-3.1build1, SHA-256 `67ceb432593fe62afbaf3bd85c73d46c66fa19433a6b58326a3248162f139b19`.
