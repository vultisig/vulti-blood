# staticlib: `--emit staticlib` for more targets

## State (cloud session, 2026-12-25, Linux x86-64)

Branch `vulti/staticlib`. It builds and its tests pass. Before this session it held notes only.

| Target | Before | Now | Checked here |
|---|---|---|---|
| Linux x64, arm64 | needed `llvm-ar` | no tool needed | ML-KEM archive identical to `llvm-ar`'s; x64 linked and run |
| Android arm64 | refused | allowed | Archive of C objects identical to `llvm-ar`'s. **A Blood package was not built**: the compiler needs the Android NDK, which is not installed here |
| Windows x64, arm64 | refused | allowed | ML-KEM archive identical to `llvm-lib`'s; linked with `lld-link`. **Not run** |
| Intel Mac | refused | still refused, with the reason | The objects themselves do not assemble (below) |
| Apple arm64 | worked | unchanged | Not checked: no Mac |
| WebAssembly | refused | refused, new wording | yes |

## What was built

- `pkg/binfmt/ar_write.blood`: writes ELF and COFF archives with their symbol tables, and refuses
  LLVM bitcode, objects of the wrong format, bad names and archives past 4 GiB.
- The linker step uses it instead of starting `llvm-ar` or `ar`; the code that searched for those is
  gone. `--lto` and `--rt-prefix` still need `ld.lld` and `llvm-objcopy`, on ELF only. Windows
  refuses both options, because COFF linkers cannot make a relocatable object.
- Refusal messages, `docs/targets.md`, `docs/guide/ffi.md` and the built-in guide say the same.

## Results

| What | Result |
|---|---|
| `pkg/binfmt/ar_write_tests.blood` (new) | 5 / 5 |
| `elf_archive_tests.blood`, with a new test that compares with LLVM's archivers on 5 targets | 6 / 6 |
| `link_apple_tests`, `rt_prefix_tests` | 23 / 23 |
| `targets_tests.blood`, the test that pins which targets are refused | 1 / 1; the rest of that file was not run (it ran out of memory here) |
| Compiler build and std store | both succeed |

ML-KEM (`blood/mlkem`, scratch copy, `--release`), built by the fork's compiler:

| Target | Archive bytes | Objects | Same bytes as LLVM's archiver |
|---|---|---|---|
| linux-x64 | 813,234 | 26 | yes |
| linux-arm64 | 869,570 | 26 | yes |
| windows-x64 | 872,190 | 29 | yes |
| windows-arm64 | 842,146 | 29 | yes |

- **linux-x64 against Rust:** `harness-mlkem`'s differential test linked to this archive: 7 / 7 tests,
  1,856,000 comparisons, 0 mismatches. The stock 0.0.22 archive gives the same counts here.
  A small C program links with both `lld`/`ld` through clang and GNU `ld.bfd`, and runs.
- **Windows:** `lld-link` resolves the exported function through the archive's index. The names left
  over are Windows system and C runtime functions, as expected without a Windows SDK.

The compiler used for these builds was made before the last commit, which only restores the Intel
Mac refusal and its wording.

## Intel Mac: why it stays refused

With the refusal lifted, the compiler stops with:

```
LLVM error: <unknown>:0: unsupported relocation with subtraction expression, symbol '_.fn_5811beb29840512a6e4eef62486a800d' can not be undefined in a subtraction expression
```

A library's trap records (`intern_site` in `compiler/llvm/runtime/trap_sites.blood`) store the
distance from the record to the function's name. In a library the names live in one object and the
records in others, and LLVM refuses that subtraction on x86-64 Mach-O. `--emit cdylib` fails the
same way. A fix must give those records another form on that target, and needs a Mac to test.

## Open

- Build a Blood package for Android with an NDK, and run it on a device.
- Link and run on Windows.
- Intel Mac code generation, as above.
- `compiler/emit/std_archive/build.blood` still starts `llvm-ar`; it was left alone.
- Lint was run on two of the changed files: exit 0, one advice note, on a function this branch did not add. The other files were not linted.

## Rerun

```sh
W=<fork worktree on vulti/staticlib>; O=<empty folder outside it>; cd $W
export BLOOD_DB=$W/.blood/store
blood load --stage-only .
blood test pkg/binfmt/ar_write_tests.blood compiler/drive_core/toolchain/elf_archive_tests.blood
blood build --dev blood.drive.main -o $O/blood-dev
BLOOD_CACHE_DIR=$O/cache BLOOD_DB=$O/store $O/blood-dev build --std-store $O/std-store
unset BLOOD_DB; export BLOOD_CACHE_DIR=$O/cache BLOOD_STD_STORE=$O/std-store
cd <copy of blood/mlkem>
$O/blood-dev build mlkem --release --emit staticlib --target linux-x64 -o <dir>/libvb_mlkem.a
cd <harness-mlkem>; VB_MLKEM_LIB_DIR=<dir> cargo test --release --locked --test differential -- --nocapture
```
