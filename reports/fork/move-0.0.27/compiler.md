# The compiler on 0.0.27

2026-12-30, on Linux x86-64. Branch `vulti/all-0.0.27` of `vultisig/blood`, **head f26e8fb6**. Nothing ships; no cryptographer has reviewed it.
**The compiler builds, and the tests of everything we carry pass. Nothing of the app or the core is re-proved on it, so no pin may move yet.** What we carry: `../carried-0.0.27.md`.

## How it was built

- Merge b44d6799: parents 4b2da821f (ours) and the tag `v0.0.27` (635fdfc3). Upstream's two release tags do not descend from each other, so the tree of `v0.0.25` was taken as the common base; git's own choice gives 171 conflicts in place of 37. 907a2307 after it changes tests only.
- Seed: upstream's `blood-0.0.27-linux-x86_64.tar.gz`, SHA-256 `cf8ed8424b7a6bf28425c3464ba9f4d4c005bd0a3c424a14df612ece0e28878a`, the same as in the release's `SHA256SUMS.txt`.
- `blood build blood.drive.main` (Release) with that seed, 8 minutes and about 7.7 GB of memory. Then its own std store.
- **The compiler to use, from f26e8fb6:** 51,361,056 bytes, SHA-256 `ac131dc785dd3676c907c3597297b7383aa8f086d9dbef1becd260f29cffbaf4`, `blood 0.0.27 (#101b7abd)`. The first one, from b44d6799 and without `std.mem.wiping`, was `8f7c8837…e49d9`.
- That compiler builds the same tree again: 50,913,568 bytes, `89e57cf6…f4575`. The two differ, since the first is upstream's machine code for our source and the second is ours. Whether a third build equals the second was not tried.

## Tests of what we carry

34 files: the 33 test files that differ from upstream's, and `cfg/emit_bir_tests`. **All pass.** By name: `scrub_e2e`, `llvm_scrub`, `trap_wipe_e2e`, `llvm_trap_wipe`, `rt/trap_wipe`, `secret_flow` (32 tests), `ct`, `aes`, `slab`, `elf_archive`, `ar_write`, `link_policy`, `emit_ir`, `llvm_simd` (45).

On the first run 5 files failed on numbers the merge moves (wire version, golden hashes, sizes, count of diagnostic codes), and 7 for want of clang 23, which upstream's tests ask for by name. `cfg/emit_bir_tests` was in both groups. With clang 23 those 7 pass whole.
Clang 23.1.8 is from `apt.llvm.org/noble`, main, `1:23.1.8~++20261215074230+8bd1f7f0e771`, each package checked against the archive's `Packages`; `clang-23` is `352aee753982760045d204853e9aa2b954c1ea34633a5bf4a9ef0dc7e2b4efae`. Only the tests use it. The clang back end was not built or measured with it.

## `std.mem.wiping`

Written by another session on `vulti/wiping-0.0.27`, read by this one against `std/rt/buf`, `str` and `sync`. Reading found one fault, mended in c4eab259: under `BLOOD_RT_GUARD=1`, when the guard's pages run out, a box was wiped past its end (the program died with "double free or corruption"). Its author's figures: nine broken copies, all caught; with it off, times within 1% and no other instructions in any fast path; a 4,000-byte value directly in a `Shared` is not wiped, a `Vec` in one is.
After a trap that an `@export` turns into an error, the thread goes on wiping until it ends: 2 to 12 times slower per allocation. Not run on arm64, macOS or Windows.

## std

All of std's test files on f26e8fb6, compiled by the compiler from b44d6799: **5,664 tests, 0 failures**, and the 6 of `std.mem.wiping`. One file holds no tests of its own (`json_derive_orphan_fixture_tests`).

## The whole suite

The 1,295 test files under `compiler`, on f26e8fb6 with its own compiler, are running as this is written. Counts follow here.
Seen in a first run, stopped to begin again on the last commit: `drive/build/multi_target_tests`, "blood run under any umask", fails on plain 0.0.27 as well. The machine runs as root, which is a likely reason and was not looked into.
