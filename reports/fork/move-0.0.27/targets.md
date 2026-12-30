# The targets on Blood 0.0.27

2026-12-30, on one Linux x86-64 machine (4 cores, 15 GB). Nothing ships; no cryptographer has reviewed it.
Branch **`vulti/targets-0.0.27`** of `vultisig/blood`, new, **head 0dda65b329878f505922c087e0cc1ca4cb9c0161**:
the fork's `vulti/all-0.0.27` at f26e8fb6, then one merge of `vulti/targets` (2e45687f, which already held `vulti/android-x64` f981fe0f): 7faf9196; one commit that changes a test, 837e89c1; then `vulti/all-0.0.27` merged again each time it moved: abfcd1d6 (registers cleared on return to C, 249d5dfa2; `android-arm64` at API 31, abfcd1d60) as f023ffaf, and **84a96f9c** (a wait inside an export frame, in std) as 0dda65b3. No branch was replaced; no pull request (the fork has none).
**Every figure for 0.0.27 below is of 0dda65b3.** The same checks were run before on 837e89c1 and on f023ffaf, with the same answers each time.

**The compiler builds, the core's static library builds for every target the branch has, and where it could be run here it answers as the Rust does: 0 wrong.**
**Not there, on 0.0.25 or now: `arm64_32` watches and Android `armeabi-v7a`.** Neither is on `vulti/targets` or `vulti/android-x64`; see the end.
**Nothing was run on an Apple system, on Android, on Windows or on an arm64 processor.** What ran, ran on this machine: natively, under qemu or under Wine. Speed was not measured.

## How it was merged

Upstream's two tags do not descend from each other, so git's own merge of `vulti/targets` into the tag gives 180 conflicts, most in files we never touched.
I began from the tag as told and took `v0.0.25` as the base: of our 129 files, 42 conflict, and 35 of those are the fork's own features (`@scrub`, the wipe at a trap, static libraries, `--emit KIND,ir`), which the fork session was merging at the same hour.
So only the targets' own changes were carried over the tag (32 files, 10 conflicts, 2 files deleted upstream), built and tested there, and the same result was then merged onto `vulti/all-0.0.27` when it appeared. The pushed history holds no second resolution of the fork's features: every file outside the 33 below is 84a96f9c's, byte for byte.

## What upstream 0.0.27 has itself, and what we still carry

Upstream's own table of targets (`docs/targets.md`) is the same in 0.0.27 as in 0.0.25, line for line. What changed is inside.

| Target | Upstream 0.0.27 itself | We carry on this branch | From `vulti/all-0.0.27` (the fork session's) |
|---|---|---|---|
| `ios-arm64`, `ios-sim-arm64` | static library and IR, built on a Mac; LTO archives lowered to native code (618c8ce49). Still reads a folder with the private `__getdirentries64` | **kept:** folders read with `getattrlistbulk`; `std.os.apple_app()` (from 314947e1e) | `--emit staticlib,ir`, by which the IR below was made |
| `watchos-arm64`, `watchos-sim-arm64` | the same; device from watchOS 26.0, simulator from 10.4 | **kept:** the same two | the same |
| `arm64_32` watches | **refused on purpose**, as before ("LP64 arm64 only (never arm64_32)") | nothing: it was never written | |
| `android-arm64` | exe and shared library with the NDK, API 28; **no static library** | **kept:** the processor the program was built for, known at compile time (from 314947e1e). **Dropped:** our route to the futex number, for upstream's 501772e4c | static library (71329e768, changed there) |
| `android-x64` | **not there** | **kept, re-made:** the target (f981fe0f, 55b80f82). **Changed:** API 31, as the fork now has `android-arm64` | static library; registers cleared on return to C |
| Android `armeabi-v7a` | not there | nothing: only a patch outside any branch | |
| `windows-x64` | experimental, tested by upstream; **no static library** | nothing of our own | static library with no `llvm-ar` |
| `windows-arm64` | experimental, cross-built only; no static library | nothing of our own | the same |
| `wasm32-unknown`, `wasm32-wasi` | exe and module, tested by upstream; instances retired after a trap (f8dbf5b5d) | nothing of our own. The compile-time facts answer "neither processor" there | `@scrub` refused there, no wipe at a trap |

**Nothing of ours could be dropped whole for something upstream now has,** except the futex route. The three things, and how each was brought to 0.0.27:

| Ours | Commit on 0.0.25 | On 0.0.27 | Why |
|---|---|---|---|
| The target `android-x64` | f981fe0f, 55b80f82 | **kept, changed** | Upstream replaced `ParsedTarget` and the target contract by a closed `TargetSpec` (458748c05, 3cb25c3aa). Its `Android` now names the processor, `Android(NativeArch)`: the 19th machine profile, the 21st target. The floor `-march=x86-64-v2` (SSE4.2, POPCNT, no AVX) is stated in `default_cpu_flag`. It is `x86_64-unknown-linux-android31` now: the fork moved Android's floor from API 28 to 31 (abfcd1d60), the floor is one constant for both processors, and its reason holds for both. `target_contract.blood` and `target_spec_tests.blood` stay deleted, as upstream deleted them |
| The processor and "an Apple app" as constants of the target | 314947e1e, 2e45687f | **kept** | Upstream's std still says "std has no compile-time arch fact yet". It is `cpu_has` with a fact mask, folded by `prune_target_blocks`; upstream's new line that marks target-dependent units took `CpuHas` in |
| ... its answer to the futex number | in 314947e1e | **dropped** | The fork's list (`../carried-0.0.27.md`) asks for upstream's 501772e4c: `AT_PLATFORM`, then `uname`. `uname_arch_word` is upstream's again. Our constant now answers `host_cpu` and `host_arch_raw` only: the shapes of `stat`, `dirent` and `epoll` records, and the numbers of `renameat2` and `membarrier` |
| Folders on iOS, watchOS, tvOS, visionOS, Catalyst read with `getattrlistbulk` | 314947e1e | **kept, smaller** | Upstream gathered its three readers into one, `read_dents_raw_fd` (7c0e2e302, 563a8fcfa), so `darwin_dents` is called in one place, not three |

**One thing to know about the dropped futex route.** Our reason for it was an x86-64 Android that translates arm64 programs: there `uname` names the kernel's processor, not the program's. Upstream's route asks `AT_PLATFORM` first. What that says to a translated program is not known here, and if it names x86-64 the program asks for system call 202 where arm64's futex is 98. **Not run; the Android session's translating emulator can tell.** If it fails there, the mend is one line in `std/rt/futex.blood` and a note in the carried list (rule 6).

The branch differs from 84a96f9c in 33 files, 419 lines more and 58 fewer: 16 of the compiler, 5 of std, 11 of tests, 1 page. From upstream's tag in 154 files.

## No wipe is lost

No line the merge adds or removes names a wipe (`wipe`, `scrub`, `zeroize`, `volatile`): 0 of them. Lines with each word in `compiler`, `std` and `pkg`, counted in the three trees:

| Word | `vulti/targets` (0.0.25) | `vulti/all-0.0.27` 84a96f9c | this branch |
|---|--:|--:|--:|
| `@scrub` | 74 | 76 | 76 |
| `wipe_on_trap` | 17 | 17 | 17 |
| `reserve_wiping`, `wipe_spare` | 0, 0 | 1, 1 | 1, 1 |
| `trap_wipe_begin`, `trap_wipe_end` | 0, 0 | 2, 2 | 2, 2 |
| `TLS_TRAP_WIPE` | 18 | 18 | 18 |
| `__blood_trap_wipe` | 28 | 28 | 28 |
| `volatile_zero` | 597 | 658 | 658 |
| `mem.wiping` | 0 | 13 | 13 |
| the two options that keep masks from becoming branches | 14, 10 | 14, 10 | 14, 10 |

The differences between the first two columns are the fork session's and are explained in `../carried-0.0.27.md`. The last two are equal in every row: this branch changes no file that holds a wipe.
The toolkit's wipes and the colour glyph texture are not in this branch: they are `vulti/ui-0.0.27`'s.

The tests of the wipes pass on this branch: `llvm_scrub` 7 of 7, `llvm_trap_wipe` 3 of 3, `std/rt/trap_wipe` 5 of 5, `std/rt/wiping` 6 of 6.

## The compiler and its tests

- Built by upstream's own 0.0.27 (`blood-0.0.27-linux-x86_64.tar.gz`, SHA-256 `cf8ed8424b7a6bf28425c3464ba9f4d4c005bd0a3c424a14df612ece0e28878a`, as its `SHA256SUMS.txt` says) with `--dev`, 3 minutes; then its own std store, 392 files.
- From 0dda65b3: SHA-256 `8abd1f39f38e5783118c18713d2fc4f6000c416ad06a907f15a28f26c66bd99d`, `blood 0.0.27`. (From f023ffaf it was `0b244cdd…1a35`; from 837e89c1 `32fccc72…8ca1`, built twice with the same bytes and the same std store.)
- The baseline is `vulti/targets` 2e45687f built by upstream's 0.0.23 (`22bc7b48…ec9a`) with `--dev`: SHA-256 begins `9d59324db6181ca0`, built twice with the same bytes.

18 test files: the 10 that the targets change or touch, and 8 of the fork's that the targets lean on.

| File | Tests | Pass |
|---|--:|--:|
| `codegen/target_profile_tests` | 3 | 3 |
| `llvm/target_profile_tests` | 7 | 7 |
| `drive_core/target_tests` | 14 | 14 |
| `drive/build/targets_tests` | 25 | 25 |
| `emit/cc_tests` | 154 | 154 |
| `std/os/fd/darwin_dents_tests` | 2 | 2 |
| `std/os/poll_entry_tests` | 13 | 13 |
| `std/rt/futex_tests` | 22 | 22, since 837e89c1 |
| `drive_core/toolchain/elf_archive_tests` | 7 | 7 |
| `drive_core/toolchain/link_toolchain_tests` | 50 | 50 |
| `llvm_scrub`, `llvm_trap_wipe`, `rt/trap_wipe`, `rt/wiping` | 21 | 21 |
| `std/sync/wait_flag_tests` (the fork's last change) | 18 | 18 |
| `llvm/cpu_features_tests` | 9 | 7 |
| `llvm/crash_trace_tests` | 16 | 11 |
| `llvm/llvm_rt_sigs_tests` | 32 | 26 |

**The 13 failures in the last three files are upstream's own:** the same 13 tests fail on plain v0.0.27 with upstream's released compiler on this machine. They ask for clang 23, which is not here (clang 18 is); the fork session has clang 23 and says they pass with it.
**837e89c1** changes one expectation of upstream's futex test: it wanted `host_cpu()` to store what the probe found. Ours answers with the constant and stores nothing, so the futex number is still found by upstream's probe alone; the test now says that, and that both name the same processor.
The whole suite was not run on this branch. The fork session runs it on its own.

## The core, target by target

The core is `mac/blood-ffi` of this repository at 1ad837e4 with the ports it gathers: one static library, **335 functions on every target and both compilers**, built by `mac/blood-ffi/build.sh` (for Windows by `checks/windows/core.sh`, which calls it).
The caller is `mac/blood-ffi/test.c`; the cases and the right answers are the Rust's (`mac/differential` over `vultisig/vulti` at 3f6bfc16, built for Linux). Seed 1, as `targets.md` had it for `vulti/targets`. The back end is each target's default.

**"0.0.25"** is `vulti/targets` 2e45687f, the same checks on the same machine today. **"0.0.27"** is this branch at 0dda65b3. The Android libraries are for API 28 on 0.0.25 and for API 31 on 0.0.27, each linked with the NDK's Bionic of its own level.

| Target | 0.0.25 | 0.0.27 | What ran, and where |
|---|---|---|---|
| `linux-x64` | 24 parts, 1,780,818 cases, 353,097 with a damaged argument: **0 wrong**, 0 traps | the same cases: **0 wrong**, 0 traps. Seed 2, 1,779,338 cases: **0 wrong** | natively |
| `android-x64` | 24 parts, 1,780,818: **0 wrong** | **0 wrong**. Seed 2, 1,779,338: **0 wrong** | natively on this Linux kernel, linked with the NDK's static Bionic. **Not on Android** |
| `linux-arm64` | 24 parts, 1,780,818: **0 wrong** | the same 24 parts: **0 wrong** | under qemu 8.2.2, linked with Ubuntu's arm64 glibc, static |
| `android-arm64` | 6 parts (activity, codes, cosign, key, log, pairing), 299,605 cases, 39,355 damaged: **0 wrong** | the same: **0 wrong** | under qemu 8.2.2 with the NDK's static Bionic. 6 parts only: it is built for ARMv8.0 with no cryptography instructions, and qemu takes 14 times as long as for `linux-arm64`. Not on Android |
| `windows-x64` | 24 parts, 1,780,818: **0 wrong**, 0 traps | **0 wrong**, 0 traps | under Wine 9.0. **Wine is not Windows** |
| `windows-arm64` | library and `test.exe` built | library and `test.exe` built | **not run**: nothing here runs arm64 Windows programs |
| `ios-arm64` | IR in 194 pieces; clang 18 makes a Mach-O arm64 object of all 194 | IR in 188 pieces; an object of all 188 | **built only, and not as a library:** no archive and no link without Apple's tools. An empty folder stood in for the SDK |
| `ios-sim-arm64` | 194 of 194 | 188 of 188 | the same |
| `watchos-arm64` | 194 of 194 | 188 of 188 | the same |
| `watchos-sim-arm64` | 194 of 194 | 188 of 188 | the same |
| `wasm32-unknown` | IR in 193 pieces; a wasm object of all 193 | 183 of 183 | **built only:** the module does not link by itself, since the library asks its host for `getentropy`, which the page gives in the web demo. No static library exists for wasm |
| `wasm32-wasi` | 193 of 193 | 183 of 183 | the same |
| `arm64_32`, `armeabi-v7a` | not there | not there | |

A copy of the core with a fault planted (`is_code_transfer` no longer lowers a letter), built by 0.0.27 for `linux-x64`: **93 wrong of 30,104**, so the cases do catch one.

**On 837e89c1 and on f023ffaf,** before the fork's later commits, the same runs gave the same: `linux-x64`, `android-x64` (API 28, then 31) and `windows-x64` 24 parts and 0 wrong, both seeds on the first two; `linux-arm64` 24 parts and 0 wrong; `android-arm64` 6 parts and 0 wrong; the Apple and wasm objects all made; the planted fault caught.

Sizes of `libvulti_blood.a`, bytes, and the first 16 digits of its SHA-256:

| Target | 0.0.25 | 0.0.27 | |
|---|--:|--:|--:|
| `linux-x64` | 17,238,792 `a2832702e64d331c` | 14,169,088 `3c6dd0adde16db99` | −17.8 % |
| `linux-arm64` | 16,985,872 `62e218b2ba6a54ec` | 13,893,864 `4f4b3a9cbc8b7ddd` | −18.2 % |
| `android-arm64` | 17,109,160 `a1fc9ad0dcb561ed` | 14,097,456 `4c430d8e53ee0e55` | −17.6 % |
| `android-x64` | 17,105,168 `5e40e8875793f873` | 14,130,504 `b334a87c206cd99e` | −17.4 % |
| `windows-x64` | 20,033,284 `75bca31944e23582` | 17,005,624 `815156cbeb28af68` | −15.1 % |
| `windows-arm64` | 18,721,050 `1496b06d0a40f45b` | 15,862,760 `5baf441ad3c6db79` | −15.3 % |
| objects for `ios-arm64` | 10,628,960 | 9,284,816 | −12.6 % |
| objects for `wasm32-unknown` | 9,757,878 | 8,182,385 | −16.1 % |

Smaller on every target; whether faster or slower was not measured, and a new compiler makes new machine code: the reading for constant time (rule 5) is the library session's and is not done by this.

**What each of our three does, looked at in the code that was made:**

- **`android-x64` has no AVX without a check.** Instructions that name a `ymm` or `zmm` register in the library: 0 on 0.0.25, 0 on 837e89c1 and 16 since f023ffaf. All 16 are in the fork's new `__blood_export_regs_clear`, which clears the registers before an entry returns to C: it reads what the running processor was found to have, and takes the AVX-512 lines only then, VEX lines for AVX, plain SSE below. The program ran here on a processor with AVX; a run on one without is not had. In the `linux-x64` library, whose floor is `x86-64-v3`, there were 71,893 on 0.0.25 and 61,910 on 837e89c1.
- **That clearing is right for `android-x64` by one line of this branch.** The fork's code asks `is_x86_64_target`, which on `vulti/all-0.0.27` lists Linux, macOS and Windows by name; f981fe0f made it ask the target's processor, so Android's x86-64 gets the x86-64 lines and not arm64's. Whoever adds a target should not go back to the list.
- **Folders.** A program that lists a folder (`lsdir`, from `vulti-wip/targets`), built to IR for five targets by both compilers: for `ios-arm64` and `watchos-arm64` it names `getattrlistbulk` and not `__getdirentries64`; for `macos-arm64` the other way round; for both Androids neither. The same on 0.0.25 and 0.0.27. The core itself names neither in its IR for the four Apple targets.
- **`getattrlistbulk` has still never listed a folder.** Only the rewriting of its records is tested, on records made by hand (2 of 2). That needs a Mac: `reports/fork/ios-core.md` on `vulti-wip/targets`, part B.

## Not done, and who can

- **A Mac:** the four Apple libraries, and the core's cases in the iOS and watchOS simulators (`ios-core.md`, about half an hour). On 0.0.27 nothing of the core has run on an Apple system.
- **Android:** the core on a device or emulator, both processors, and **the futex number under a translating emulator** (above).
- **Windows:** the same library on a real Windows, x64 and arm64.
- **arm64 hardware:** `linux-arm64` and `android-arm64` ran only under qemu.
- A second seed but for the two above, the clang back end beside the built-in one, the searches of memory and of freed blocks, speed against the Rust, the whole compiler suite: not run for the targets. Those are the library session's and the fork session's on `linux-x64`.
- **`arm64_32` watches** (Series 6 to 8, SE 2, first Ultra): upstream still refuses the target, and ours was never written. Nothing to move.
- **Android `armeabi-v7a`:** the owner's patch (`reports/fork/armv7/work-in-progress.patch` on `vulti-wip/targets`, 47 files) applies to `vulti/targets` as it is. To 0.0.27 it does not: `git apply --3way --check` stops in 15 places, most of them where upstream's `TargetSpec` replaced what the patch edits. No program was ever made for ARM with it, on either version. It is on no branch, so nothing was merged.
- wasm: the web demo's own build (`web-demo/build.sh`) is the web session's on 0.0.27.

## Tools fetched, with what was received

| What | From | SHA-256 |
|---|---|---|
| Blood 0.0.27, the seed | github.com/anomalyco/blood, release | `cf8ed8424b7a6bf28425c3464ba9f4d4c005bd0a3c424a14df612ece0e28878a`, as its SHA256SUMS |
| Blood 0.0.23, the baseline's seed | the same | `22bc7b4896607dfc0d69dab91db54416b94367b81646e77d12054f682866ec9a` |
| Android NDK r29 | dl.google.com | `4abbbcdc842f3d4879206e9695d52709603e52dd68d3c1fff04b3b5e7a308ecf`, as `reports/android/linux-sdk.md` |
| llvm-mingw 20250709, ucrt | github.com/mstorsjo/llvm-mingw, release | `60cafae6474c7411174cff1d4ba21a8e46cadbaeb05a1bace306add301628337`, as `reports/windows/tools.md` |
| Windows SDK 10.0.26100.1742: headers, x64, arm64 | api.nuget.org | `cea18bcd…8eb2`, `5d6f1517…a4b1`, `03e50505…6343`, as `reports/windows/tools.md` |
| qemu-user 8.2.2, Wine 9.0, the arm64 glibc and gcc | Ubuntu 24.04 | apt's check |

Upstream was read (the tag and two releases) and not written to.

## To do it again

Linux x86-64 with clang 18, about 40 GB. `B` is the compiler, `S` its std store.

```sh
git clone --branch vulti/targets-0.0.27 https://github.com/vultisig/blood src && cd src
BLOOD_TOOLCHAIN_AUTO=0 <upstream's blood 0.0.27> build --dev blood.drive.main -o $B && $B build --std-store $S
export BLOOD_STD_STORE=$S VB_BLOOD=0.0.27 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 ANDROID_NDK_HOME=<NDK r29>   # and $B first on PATH as `blood`
# from this repository; W is "--with mac/blood-ffi/for-tests/list_hold --with mac/blood-ffi/for-tests/shared_state"
sh mac/blood-ffi/build.sh $W [--target linux-arm64|android-arm64|android-x64] -o $D
cc -O2 -I$D mac/blood-ffi/test.c $D/libvulti_blood.a -o $D/test -lm -lpthread -ldl                                 # linux-x64
aarch64-linux-gnu-gcc -static -O2 -I$D mac/blood-ffi/test.c $D/libvulti_blood.a -o $D/test -lm -lpthread -ldl      # linux-arm64, run with qemu-aarch64
$NDK/x86_64-linux-android28-clang -static -O2 -I$D mac/blood-ffi/test.c $D/libvulti_blood.a -o $D/test -lm -ldl    # android-x64; aarch64-... and qemu-aarch64 for arm64
vb-mac-cases 1 1 <part> | $D/test                                                                                   # the last line counts the wrong ones
WIN=/opt/win GEN=vb-mac-cases checks/windows/core.sh build $D && SEEDS=1 checks/windows/core.sh cases $D           # ARCH=arm64 builds the other
(cd $D/src/vulti_mac && BLOOD_IOS_SDK=<an empty folder> blood build vulti_mac --release --emit staticlib,ir --target ios-arm64 -o $I)   # cdylib,ir for wasm32
for f in $I/*.ll; do clang-18 --target=<the triple in the file> -c -O2 $f -o ${f%.ll}.o; done
```

Wine 9.0 of Ubuntu stops with "free(): invalid pointer" when `/run/user/<uid>` is missing: make it first.
