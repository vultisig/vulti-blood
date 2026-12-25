# Which compiler makes a release, and which of my findings hold where

Linux x86-64, 2026-12-25. Blood 0.0.22 (stock) and `vulti/all` at 6a1067b6. The built-in LLVM is
version 20 here, clang is 18.

## `BLOOD_RELEASE_CC` and shared libraries: confirmed in the source

A release `--emit cdylib` on ELF and Apple defaults to ThinLTO (`lto_mode_for`, `compiler/drive_core/link_policy.blood`).
ThinLTO needs bitcode, which the built-in LLVM does not write, so `release_build_in_process_with`
(`compiler/emit/cc_digest.blood`) goes to clang before it looks at the variable. So:

| Release build, stock | Back end |
|---|---|
| staticlib | built-in LLVM; clang with `BLOOD_RELEASE_CC=clang` |
| cdylib | clang, ThinLTO, **whatever the variable says** (same file three times: d3abd8b993) |
| cdylib `--lto off` | as staticlib: the variable works (ef501328fa, and 26166a6e41 with `=clang`) |

So only `=libllvm` was ignored: clang is what `=clang` asks for. **On `vulti/all` it is honoured**: `BLOOD_RELEASE_CC=libllvm`
turns the ThinLTO default off, and the file equals the one of `--lto off`. An `--lto` that is written out still wins,
without a message. The build does not print its back end.

## My findings, by path

All of them were measured on **staticlib** first. Now on cdylib too:

| Finding | staticlib, both back ends | cdylib, the default | cdylib `--lto off` |
|---|---|---|---|
| wipe helper's call deleted (minimal package) | deleted | deleted | deleted |
| the same, `unlock`'s Ed25519 | deleted | **kept** | deleted |
| ... with `--lto full` | all three curves deleted | all three deleted | |
| fixed by `vulti/keep-wipes` | yes | yes | yes |
| masks to branches: FROST `times_16`, P-256 `minv`, no `black_box` | 6 and 2 extra jumps | the same | the same |
| fixed by `vulti/no-mask-branches`, first version | yes | **no for FROST**: 6 left | yes |
| ... now (the linker gets the options too) | yes, also with `--lto thin` and `full` | yes | yes |
| `row` and `add_row` called, 12 times | yes | **no, inlined** | yes |
| fixed by `vulti/inline-copies` | yes | not needed | yes |
| `@scrub`: marked passkey, registers and stack, the refused calls too | nothing left | nothing left | nothing left |

The other `@scrub` counts (seal, vault3, cosign) are staticlib only.

## Speed differs too

passkey, `vulti/all`, best of 6:

| | JSON | `folds` |
|---|---|---|
| staticlib: stock / no marks / marks | 731 / 717 / 801 ns | 64.3 / 60.9 / 63.6 us |
| cdylib: stock / no marks / marks | 740 / 720 / **870** ns | 64.9 / 65.4 / **73.1** us |

**In a cdylib the marks cost more**: 21% on JSON and 12% on `folds`, against 12% and 4%. With the ports' reported stock ratios that
would be about 1.02 and 1.03 of Rust: over the bar. Partly placement: the order of functions alone moves
JSON by 3% either way (`scrub.md`), and the staticlib column was a lucky order. The rest is not explained. My earlier speed results are all for staticlib.

Rerun: `mask-branches/emit-kinds.sh`.
