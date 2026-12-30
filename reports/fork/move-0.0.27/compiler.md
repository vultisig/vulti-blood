# The compiler on 0.0.27

2026-12-30, on Linux x86-64. Branch `vulti/all-0.0.27` of `vultisig/blood`, **head abfcd1d6**. Nothing ships; no cryptographer has reviewed it.
**The compiler builds, and the tests of everything we carry pass. Nothing of the app or the core is re-proved on it, so no pin may move yet.** What we carry: `../carried-0.0.27.md`.

## How it was built

- Merge b44d6799: parents 4b2da821f (ours) and the tag `v0.0.27` (635fdfc3). Upstream's two release tags do not descend from each other, so the tree of `v0.0.25` was taken as the common base; git's own choice gives 171 conflicts in place of 37. 907a2307 after it changes tests only.
- Seed: upstream's `blood-0.0.27-linux-x86_64.tar.gz`, SHA-256 `cf8ed8424b7a6bf28425c3464ba9f4d4c005bd0a3c424a14df612ece0e28878a`, the same as in the release's `SHA256SUMS.txt`.
- `blood build blood.drive.main` (Release) with that seed, 8 minutes and about 7.7 GB of memory. Then its own std store.
- **The compiler to use, from abfcd1d6:** 51,363,808 bytes, SHA-256 `a74e793878986398ff0df51862175ade960b4c284ccc881a3efe3bc2554085f6`, `blood 0.0.27 (#3f410313)`. It takes the place of `ac131dc7…baf4` (f26e8fb6) and `8f7c8837…e49d9` (b44d6799).
- That compiler builds the same tree again: 50,915,936 bytes, `45906c8b…35ad`. The two differ, since the first is upstream's machine code for our source and the second is ours. Whether a third build equals the second was not tried.

## The recipe that gives this compiler on every machine

Ubuntu 24.04, x86-64, with `clang-18` and `lld-18` 1:18.1.3-1ubuntu1 and `libllvm20` 1:20.1.2-0ubuntu1~24.04.3 (`libLLVM.so.20.1`, SHA-256 `4b93481bd1c9d42c0951275dd275d4a9d30db78c309ae2cc0405669bc6dbbf8a`). clang 23, lld 23 and libllvm23 may be installed beside them.

```sh
git worktree add --detach FRESH abfcd1d60     # a new checkout, never one that was built in
cd FRESH
unset BLOOD_STD_STORE BLOOD_DB BLOOD_CPU BLOOD_LTO
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_CACHE_DIR=EMPTY \
  BLOOD_CC=/usr/bin/clang-18 BLOOD_RELEASE_CC=libllvm \
  BLOOD_LIBLLVM=/usr/lib/x86_64-linux-gnu/libLLVM.so.20.1
SEED/blood build --release blood.drive.main -o OUT   # SEED: upstream's own 0.0.27
sha256sum OUT     # a74e793878986398ff0df51862175ade960b4c284ccc881a3efe3bc2554085f6
```

Run so with clang 23 and lld 23 first in `PATH`: that hash. Without the three names and without LLVM 23 on the machine it comes out too, in four builds by three sessions.

What moves the bytes, each seen:

| What differs | Code (`.text`) | `#` of `--version` | SHA-256 |
|---|---|---|---|
| nothing | `78b5c2cb` | `3f410313` | `a74e7938` |
| lld 23.1.8 in place of 18.1.3 | the same | the same | `0285ca63` |
| lld 23.1.8 and libLLVM 18.1.3 in place of 20.1.2 | **another** (`1acba7cf`) | `2f535f3a` | `cfcfd93a` |
| a used cache and an old store in the tree (the toolkit session's) | the same | `423322bb` | `4824c93f` |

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

## android-arm64 is built for API 31

abfcd1d6. Below API 29 clang reads each thread-local through a call (checked: 2 calls for 2 variables at 28, none at 31). `android28` to `android30` are refused as names now.

## std

All of std's test files on f26e8fb6, compiled by the compiler from b44d6799: **5,664 tests, 0 failures**, and the 6 of `std.mem.wiping`. One file holds no tests of its own (`json_derive_orphan_fixture_tests`).

## The whole suite

The 1,296 test files under `compiler`, on abfcd1d6 with its own compiler, are running as this is written. Counts follow here. Before it, the 24 test files the last two commits touch: 739 tests, 736 passed, 1 skipped (Windows only), 3 failed, of which one was an old expectation, mended and run again, and two fail on plain 0.0.27 too (`emit/cc_tests`: "C23 #embed guards…", "external allow_ffi c_sources confinement…").
An earlier run on f26e8fb6 was stopped at batch 25 of 84 when the commit changed. It saw `drive/build/multi_target_tests`, "blood run under any umask", fail, as it does on plain 0.0.27 (the machine runs as root, a likely reason, not looked into), and one test pass its time limit of 300 s.
clang 23 here needs Ubuntu's `libz3-4` 4.8.12-3.1build1, SHA-256 `67ceb432593fe62afbaf3bd85c73d46c66fa19433a6b58326a3248162f139b19`.
