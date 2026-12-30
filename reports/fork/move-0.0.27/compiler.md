# The compiler on 0.0.27

2026-12-30, on Linux x86-64. Branch `vulti/all-0.0.27` of `vultisig/blood`, head 907a2307. Nothing ships; no cryptographer has reviewed it.
**The compiler builds, and the tests of everything we carry pass. Nothing of the app or the core is re-proved on it, so no pin may move yet.** What we carry: `../carried-0.0.27.md`.

## How it was built

- Merge b44d6799: parents 4b2da821f (ours) and the tag `v0.0.27` (635fdfc3). Upstream's two release tags do not descend from each other, so the tree of `v0.0.25` was taken as the common base; git's own choice gives 171 conflicts in place of 37. 907a2307 after it changes tests only.
- Seed: upstream's `blood-0.0.27-linux-x86_64.tar.gz`, SHA-256 `cf8ed8424b7a6bf28425c3464ba9f4d4c005bd0a3c424a14df612ece0e28878a`, the same as in the release's `SHA256SUMS.txt`.
- `blood build blood.drive.main` (Release) with that seed, 8 minutes and about 7.7 GB of memory. Result: 51,360,480 bytes, SHA-256 `8f7c88375d6061b23a421abea1cdc0f1afaaf37129958c343f9677c21bee49d9`, `blood 0.0.27 (#df019716)`; then its own std store.

## Tests of what we carry

34 files: the 33 test files that differ from upstream's, and `cfg/emit_bir_tests`. **All pass.** By name: `scrub_e2e`, `llvm_scrub`, `trap_wipe_e2e`, `llvm_trap_wipe`, `rt/trap_wipe`, `secret_flow` (32 tests), `ct`, `aes`, `slab`, `elf_archive`, `ar_write`, `link_policy`, `emit_ir`, `llvm_simd` (45).

On the first run 5 files failed on numbers the merge moves (wire version, golden hashes, sizes, count of diagnostic codes), and 7 for want of clang 23, which upstream's tests ask for by name. `cfg/emit_bir_tests` was in both groups. With clang 23 those 7 pass whole.
Clang 23.1.8 is from `apt.llvm.org/noble`, main, `1:23.1.8~++20261215074230+8bd1f7f0e771`, each package checked against the archive's `Packages`; `clang-23` is `352aee753982760045d204853e9aa2b954c1ea34633a5bf4a9ef0dc7e2b4efae`. Only the tests use it. The clang back end was not built or measured with it.

## The whole suite

The 1,295 test files under `compiler`, against plain 0.0.27, are running as this is written; so is the build of the compiler by itself. Counts follow here.
