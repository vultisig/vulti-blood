# Building the compiler fork on an Apple silicon Mac

For the Mac session (decision 27). 2026-12-26. **No Mac was at hand:** what is marked *here* was run on Linux x86-64, the rest is read from upstream's sources
and release job. Nothing ships and no cryptographer has reviewed it.

**What:** `vultisig/blood`, branch `vulti/all-0.0.23`, commit `ee53718285427d23b6ed0186e4393b4339b2b2a2`: upstream v0.0.23 and eleven commits. The eleventh, of 27 December, makes arm64 masks faster; a build of the ten before it (`0236ff9a`) is still right, only slower there.

## You need

- Apple silicon, macOS 15 or newer (upstream's floor), Xcode's command line tools (`clang`, `ld`, `libtool`, `codesign`). Upstream builds its Mac release on
  macOS 15 with nothing else.
- Upstream's own 0.0.23 for Mac as the seed. Memory: 6 GB free for each build here, so one build at a time. Disk: allow 10 GB.
- No Homebrew LLVM. If one is there, see trap 2.

## Steps

```sh
# 1. The seed, checked against the sum in upstream's release notes.
mkdir -p ~/blood23/seed && cd ~/blood23
curl -fLO https://github.com/anomalyco/blood/releases/download/v0.0.23/blood-0.0.23-macos-arm64.tar.gz      # 130 MB
echo "f211878a859e2c230a952092a10b07979783afc18d68ab321f4ea927c3e34355  blood-0.0.23-macos-arm64.tar.gz" | shasum -a 256 -c
tar -xzf blood-0.0.23-macos-arm64.tar.gz -C seed && seed/blood --version                                    # blood 0.0.23 (...)

# 2. The source.
git clone --branch vulti/all-0.0.23 https://github.com/vultisig/blood src && git -C src rev-parse HEAD      # ee537182...

# 3. The compiler, its standard library, and the checks. No network.
<vulti-blood>/reports/fork/build-macos/build.sh ~/blood23/seed/blood ~/blood23/src ~/blood23/fork

# 4. In every shell that builds a port:
. ~/blood23/fork/env.sh
```

Step 3 by hand, if the script gets in the way (two commands, in `src`, `BLOOD_STD_STORE` and `BLOOD_DB` unset):
`BLOOD_CACHE_DIR=~/blood23/fork/cache-seed seed/blood build --dev blood.drive.main -o ~/blood23/fork/blood`, then
`BLOOD_CACHE_DIR=~/blood23/fork/cache ~/blood23/fork/blood build --std-store ~/blood23/fork/std-store`. An earlier branch took 2 minutes and 51 seconds for these on an 18-core
Mac (`emit-ir.md`). `blood build` prints nothing until it is done.

`--dev` means that the *compiler* is not optimised: it runs slower, what it builds is the same code. Upstream's release job adds ThinLTO, a profile, `strip` and a new
signature; not needed here. If you do strip the binary, sign it again (`codesign --force --sign - <file>`), or macOS kills it.

## Then the Mac library

*Here,* on Linux, `mac/blood-ffi/build.sh` with this fork built all 184 functions of main at f1448f8d, on both back ends. That library against the Rust (`mac/differential/run.sh`, two seeds,
both back ends): 5,939,390 cases in all, counted once for each back end, 0 wrong, 0 traps. The script now takes 0.0.22 and 0.0.23, uses the first `blood`
in the `PATH` and prints its hash. **Compare that hash with the fork's:** the stock compiler and the fork both call themselves 0.0.23.

**The library needs macOS 14.4.** Blood ignores `MACOSX_DEPLOYMENT_TARGET` below 14.4 without a word and builds for 15.0 (shown here), since its locks use a macOS call that came with 14.4. The script sets 14.4. The app's own
floor is 14.0 (`apple/project.yml`): **set the app to 14.4 too for this experiment,** or the linker will warn that the library is newer, and the app may not start on 14.0 to 14.3.

## What in our eleven commits depends on the platform

| Commit | On a Mac |
|---|---|
| bc97df0b `@constant_time` | nothing: it reads the source |
| 16955b00 `emit-ir` | listings by clang; **the right tool to read arm64 code with**: `--emit staticlib,ir --opt 3` |
| 03f1c045 trap-wipe | shared code, but its lock lies beside a word the Mac runtime uses (`ROOT_DARWIN_TLS_LOCK`, `ROOT_DARWIN_TLS_OWNER`); a test checks that no two overlap. **Never run on a Mac** |
| 0621adbc `@scrub` | **arm64 code of its own**: zeroes the general and vector registers, with the upper halves of `v8` to `v15` by hand. Not cleared: `x18`. **Never run on arm64** |
| 9017ec8a staticlib | Apple archives still go through `libtool`; only the refusal's text for Intel changed |
| 321825fc keep-wipes | nothing special |
| c553cc4c no-mask-branches | one of the two switches is x86-64 only; the other, against loop unswitching, holds. Whether arm64 has branches of its own from masks: not measured on this fork |
| a50c2e79 inline-copies | nothing special |
| 78dbe08c scrub warning, `RELEASE_CC` | **the warning for unmarked functions is Linux only.** On a Mac a forgotten mark is silent |
| 0236ff9a | tests |
| ee537182 arm64 masks | **arm64 alone.** `bitmask()` of 32 or 64 lanes from the bytes, not from a `<32 x i1>`. `std.bytes.find` had 248 lane moves in its block scan. Here, under qemu: 1,908,000 comparisons of masks and of `std.bytes.find` with plain loops, 0 wrong; lane moves in that archive 618 before, 2 now. A mask that was fine takes about 3 instructions more for 32 lanes. The two SIMD test files with clang 18: 42 tests, 28 fail as they do without the change (most want clang 23), the new one passes, and fails on the old code. **Not timed on arm64** |

*Here,* p256, mldsa and keys, a `@scrub` function and a trap-wiped `Secret` were compiled for `macos-arm64` up to Apple's `libtool`, which Linux lacks. The wipes are in the assembly. The compiler itself
compiles whole for `macos-arm64` too, and stops where Linux's linker is started in place of Apple's. The script was run on Linux: the compiler it makes is the one built here before, byte for byte (`4f233e4b272e2e36...`), its library seals, and both marks
build. Its last step, the five test files, was killed there for want of memory beside other work; run alone it passes, 54 of 54.

## What the tests should say

The script ends with five test files, which here pass whole (1, 1, 5, 11 and 36 tests) and are not switched off on a Mac. **The first is the one that matters:** it traps with a `Secret` alive and looks for it.

The other test files the fork changes: on Linux without clang 23, 984 passed and 45 failed, of which 44 fail on plain v0.0.23 too (`upstream-0.0.23/fork-tests.txt`); the last is corrected. A Mac's numbers will differ:
Apple's clang calls itself by other numbers and many of these tests want clang 23. So **do not read a failure alone: run the same file from plain v0.0.23, which is commit `f3fc22cb` of the same branch, and compare the names.**

```sh
cd ~/blood23/src; unset BLOOD_STD_STORE        # in the compiler's own checkout std comes from the checkout
blood test $(git diff --name-only f3fc22cb HEAD | grep _tests.blood)      # 33 files
git worktree add ../plain f3fc22cb && cd ../plain && blood test <the files that failed>
```

## Traps

1. **A cache for each back end, and for each compiler.** One cache for two back ends has given a library of the wrong one without a word. Change `BLOOD_CACHE_DIR` whenever you change `BLOOD_RELEASE_CC`.
2. **Homebrew's LLVM switches the back end.** Blood looks for `libLLVM.dylib` under `/opt/homebrew/opt/llvm` and, if it is there, builds releases with it instead of Apple's clang. `env.sh` sets
   `BLOOD_RELEASE_CC=clang`, so that results do not depend on what is installed. Write down which back end each number came from.
3. **A std store fits one compiler binary only.** Build the compiler again and its store must be built again; the script does both.
4. **`BLOOD_TOOLCHAIN_AUTO=0`.** Otherwise Blood may fetch and run the stock compiler a project's pin names, in place of the fork.
5. **Do not set `BLOOD_DB`** when building a port: it ties Blood to the compiler's checkout.
6. The cache is not trimmed enough by itself (it filled this machine three times). `blood cache prune --max-gb 5` trims the shared part and this checkout's own; every other package built keeps some 180 MB in
   `$BLOOD_CACHE_DIR/v1/ws/`, which can be deleted whenever no build runs.
7. **No Intel library:** `--emit staticlib` refuses `macos-x64`. Build the app for arm64 alone.
8. A port that 0.0.22 takes may be refused with `view_escapes`. That is a false alarm of 0.0.23; `code_import` is already written round it.

## Please report back

The compiler's `--version` line, the five test files, both timings, and for the library its size, sum and back end. Still open, and only a Mac can say: whether `@scrub` leaves nothing behind on arm64, whether a trap wipes, and speed.
