# The targets on Blood 0.0.27

2026-12-30, on one Linux x86-64 machine (4 cores, 15 GB). Nothing ships; no cryptographer has reviewed it.
Branch **`vulti/targets-0.0.27`** of `vultisig/blood`, new, **head 0dda65b329878f505922c087e0cc1ca4cb9c0161**:
the fork's `vulti/all-0.0.27` at f26e8fb6, then one merge of `vulti/targets` (2e45687f, which already held `vulti/android-x64` f981fe0f): 7faf9196; one commit that changes a test, 837e89c1; then `vulti/all-0.0.27` merged again each time it moved: abfcd1d6 (registers cleared on return to C, 249d5dfa2; `android-arm64` at API 31, abfcd1d60) as f023ffaf, and **84a96f9c** (a wait inside an export frame, in std) as 0dda65b3. No branch was replaced; no pull request (the fork has none).
**Every figure for 0.0.27 below is of 0dda65b3.** The same checks were run before on 837e89c1 and on f023ffaf, with the same answers each time.

**This commit is the one compiler for every platform** (the coordinator's decision of 30 December, with the fork session): built by the recipe of `compiler.md` it is `eb60a19bae93625bf17239b2fc25478b135462f7334b263f800d99337d6f538f`, 51,366,048 bytes, `blood 0.0.27 (#aee9ed64)`; built here too, the fourth build with that hash. The branch is closed to me; the fork session has since put one commit on it, the candidate 565f42c7b (`f77f9ca7…b712b`), for which the core comes out byte for byte the same on every target (its own section below). The watch's 32-bit targets are begun on `vulti/targets-watch` (the last section).

**The compiler builds, the core's static library builds for every target the branch has, and where it could be run here it answers as the Rust does: 0 wrong.**
**Not in this pin: `arm64_32` watches and Android `armeabi-v7a`.** Both are in the head for the next one, `vulti/next-pin` 0456e1ffa; see "After the pin".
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

- The compiler my runs used was built by upstream's own 0.0.27 (`blood-0.0.27-linux-x86_64.tar.gz`, SHA-256 `cf8ed8424b7a6bf28425c3464ba9f4d4c005bd0a3c424a14df612ece0e28878a`, as its `SHA256SUMS.txt` says) with `--dev`, 3 minutes; then its own std store, 392 files.
- From 0dda65b3, **this `--dev` build, not the pinned one** (see the next section): SHA-256 `8abd1f39f38e5783118c18713d2fc4f6000c416ad06a907f15a28f26c66bd99d`, `blood 0.0.27`. (From f023ffaf it was `0b244cdd…1a35`; from 837e89c1 `32fccc72…8ca1`, built twice with the same bytes and the same std store.)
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

## The pinned compiler and the one my counts were made with

My counts below were made with a `--dev` build of 0dda65b3 (`8abd1f39…d99d`, 114,690,840 bytes), with no back end, clang or libLLVM named. The pinned compiler is the recipe's release build, `eb60a19b…f538f`. So the core was built once more for every target with the pinned one under the release settings (`BLOOD_RELEASE_CC=libllvm`, `BLOOD_LIBLLVM` the pinned 20.1.2 `4b93481b…bf8a`, `BLOOD_CC=/usr/bin/clang-18`), and what came out was compared with what the counts were made on:

| Target | Pinned compiler, release settings | What the counts were made on | |
|---|---|---|---|
| `linux-x64` | `3c6dd0adde16db99` | `3c6dd0adde16db99` | the same bytes |
| `linux-arm64` | `4f4b3a9cbc8b7ddd` | `4f4b3a9cbc8b7ddd` | the same bytes |
| `windows-x64` | `815156cbeb28af68` | `815156cbeb28af68` | the same bytes |
| `windows-arm64` | `5baf441ad3c6db79` | `5baf441ad3c6db79` | the same bytes |
| `ios-arm64`, `ios-sim-arm64`, `watchos-arm64`, `watchos-sim-arm64` | 188 pieces each | 188 each | the same IR and the same objects, all four |
| `wasm32-unknown`, `wasm32-wasi` | 183 pieces each | 183 each | the same IR and the same objects |
| `android-x64` | `a12be14add310fd9` | `b334a87c206cd99e` | **other bytes, by the setting, not the compiler** |
| `android-arm64` | `5c59711ecc09fe12` | `4c430d8e53ee0e55` | the same |

**So every count below stands for the pinned compiler.** For Android the difference is `BLOOD_CC`: with `clang-18` named, Android's objects are made by clang 18; with it unset, by the NDK's own clang, and then the pinned compiler gives `b334a87c…` and `4c430d8e…`, my bytes exactly. Both were run: with clang 18, `android-x64` 24 parts, 1,780,818 cases, **0 wrong**; `android-arm64` 6 parts, 299,605 cases, **0 wrong**.
**The pins must say which clang makes Android's objects.** I would name the NDK's (r29): the Android session links with it anyway, and one clang fewer is in play.

**Which compiler each platform is built with: the same one, `vulti/targets-0.0.27` at 0dda65b3, `eb60a19b`.** It is `vulti/all-0.0.27` at 84a96f9c with 33 files more, and for the targets that `all-0.0.27` has it changes three things only: `std.os.host_cpu` and `host_arch_raw` answer from a constant (records and two system call numbers; not the futex number), folders on Apple's systems other than macOS are read with `getattrlistbulk`, and `is_x86_64_target` asks the processor. I did not compare the IR of the two compilers for those targets; the core proved on this one is the answer I have. `android-x64` exists on this one alone.

### The candidate that follows it: 565f42c7b, and the core is the same bytes

The fork session added one commit to the branch after it was closed, with the coordinator's word: **565f42c7b3009970a736a6168a2c240641a4c5e0**, "a constant may reach a question about the target". It mends a fault my "CPU as a constant" caused: the check before compile-time evaluation refused every `cpu_has`, so a `const` that could reach `std.os.host_cpu` no longer compiled (`std/sys/thread_tests`). The mend lets through a `cpu_has` whose mask is a fact of the target; code generation is untouched. I read it and its five tests.

Built by the recipe here (fresh checkout, empty cache): `f77f9ca7f8b27d60757b2b9268a34e229b819e658cc873dbdb2f5792b49b712b`, 51,366,240 bytes, as the fork session announced.

**The core built by it against the core built by `eb60a19b`, both recipe compilers, the core frozen at vulti-blood 6cee705a: identical for every target** (31 December).

| Target | What was compared | Both give |
|---|---|---|
| `linux-x64` | the static library (the shipped pipeline) | `3c6dd0adde16db99`, 14,169,088 bytes |
| `linux-arm64` | the static library | `4f4b3a9cbc8b7ddd`, 13,893,864 |
| `android-arm64` | the static library, with the NDK's clang and with clang 18 | `4c430d8e53ee0e55`; `5c59711ecc09fe12` |
| `android-x64` | the static library, with the NDK's clang and with clang 18 | `b334a87c206cd99e`; `a12be14add310fd9` |
| `windows-x64` | the static library, both built on the day with the same `cc.sh` | `6e0bb75c3231c7c2`, 17,005,624 |
| `windows-arm64` | the same | `37292b2a0ec56e7b`, 15,862,760 |
| `ios-arm64`, `ios-sim-arm64`, `watchos-arm64`, `watchos-sim-arm64` | **not a shipped object:** the IR (188 pieces each) and my clang-18 objects of it | IR `56f2e2558352eb6e`, `f08a0ba53787729c`, `6ca86383400f1e03`, `4bc3e23b70ce9ed3`; objects `e5f430af42cf48ca`, `d045de6a7f9031da`, `d7f7d356d920ec3c`, `30941d1b53208a2d` |
| `wasm32-unknown`, `wasm32-wasi` | the same, 183 pieces each | IR `4349b483d7d32c8a`, `ec668860265ed9e3`; objects `32163c40d130eec5`, `32ebf75e539dd8cc` |

Nothing was run anew for it: the bytes are the ones that ran. The two Windows hashes are not those of the tables below (`815156cbeb28af68`, `5baf441ad3c6db79`): the archive names its members by a key that takes in the bytes of `windows/pkg/toolchain/cc.sh`, which vulti-blood 3f69f05f changed; all 188 objects inside are the same.

**A mistake of mine in the order of work:** the coordinator asked for this comparison at 19:18 on 30 December and held the pin on it. I did not read my queue until 00:48 and worked on `armeabi-v7a` meanwhile; the comparison was sent at about 02:30.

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

**What these hashes are of, since they were taken for another library's:** the whole file `libvulti_blood.a` that `mac/blood-ffi/build.sh --with for-tests/list_hold --with for-tests/shared_state [--target T]` makes, 335 `vb_mac_*` functions and two folders of test-only exports, from this repository at 27a30737 (0.0.27) and 1ad837e4 (0.0.25). It is the Mac library built for each target as a proof of the target. **It is not `android/core`, not the Wear library and not what any release script builds:** those have other hashes, and none of mine belongs in a pin as "expected". The Android ones are with the NDK r29's clang 21; the Windows ones with llvm-mingw's clang 20.1.8, which `checks/windows/core.sh` names; the Apple and wasm objects I made myself from Blood's IR with clang 18.1.3 (`-c -O2`), not by Blood's own pipeline, and no wasm module was linked.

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

## The watch: `arm64_32` and `armeabi-v7a`

Branch **`vulti/targets-watch`** of `vultisig/blood`, new; **not** part of the pinned compiler. Head **826127a618393ef7feab27199bdf5f9004081d37**: six commits on 0dda65b3, a merge of the candidate 565f42c7b (171d02d91; the branch was pushed, so it is merged, not rebased), then 58cbbf012 (the wait and wake calls), 7db3d8119 (the link on a Mac) and 826127a61 (the clock), all below. **The byte rule holds for that head:** all twelve other targets as the candidate and the pin give them (six libraries; IR and clang-18 objects of four Apple and both wasm32 ones). The core's `arm64_32` IR is `aa231605eeb6d738`, emitted twice with the same bytes. **The Apple Watch session ran that head whole, under emulation:** all 24 parts, 1,780,458 cases, 0 traps, 0 wrong; std's clock against the host's with the real 8-byte record, 100 of 100 right (100 of 100 wrong before 826127a61); traps, `@scrub` and refused mappings, 25,201 checks each, 0 wrong. Not on a watch. The six commits (847194a4a: the target; 7d3aa027c: the system's calls; cfbef15ba: the processor's AES and SHA-2; 81d797d6d: `@scrub`; a82b9a630: no crash trace; 42ce8ddaa: a failed `mmap`). It is for the next pin or for a watch compiler of its own, by the rule at the end.

### What 0dda65b3 does for them: nothing

`arm64_32` is refused by name ("Apple app slices are arm64 LP64 only"), `armv7k` and `armv7` are no processor the compiler knows. Upstream 0.0.27 has nothing towards either: its only 32-bit targets are the two wasm32 ones, which is why pointer width is already a fact of a target and Blood's own code (layouts, strings, the allocator) is written for both widths.

### `arm64_32`: the target is there and the system's calls are C's

`watchos-arm64_32`, `arm64_32-apple-watchos10.4`, CPU `apple-s4`: the 20th machine profile. It keeps the A64 processor and differs by pointer width; a new C convention, `Aapcs64Ilp32`, makes lengths and sizes cross to C as 32 bits.

- **The core's IR for it: 188 pieces, and clang 18 makes an `arm64_32` Mach-O object of all 188** (at the head 9,252,384 bytes; for `watchos-arm64` 9,284,816). Before the new C convention 72 of the 188 failed, all on one fault: an entry's length parameter was declared 64 bits wide and read as 32.
- The 5 test files that count targets pass again (3, 7 and 14 tests; in the other two only upstream's clang-23 tests fail, as on 0dda65b3).
- **The calls to the system (step 1 below) are done.** In the core's IR for it, every C function is now declared as C declares it for `arm64_32`: a pointer where std holds an address in 64 bits, 32 bits for `size_t` and `long`. 17 functions changed (`mmap`, `munmap`, `mprotect`, `madvise`, `dlopen`, `dlsym`, `dlerror`, `pthread_self`, `pthread_setspecific`, `pthread_attr_setstacksize` and `setguardsize`, `sysconf`, `sysctl`, `sysctlbyname`, the `os_sync_*`), by the rule that was there for the C memory calls. The only 64-bit words left toward C are C's own (`off_t`, `uint64_t`, `long long`). 188 of 188 pieces still compile. Read against C's prototypes by me, **not yet against clang's IR with Apple's headers: that is the first Mac sitting.**
- **The other targets do not move.** With the compiler of the first commit the core comes out byte for byte as with the pinned one for every other target: the six libraries (`linux-x64` `3c6dd0adde16db99`, `linux-arm64` `4f4b3a9cbc8b7ddd`, `android-arm64` `4c430d8e53ee0e55`, `android-x64` `b334a87c206cd99e`, `windows-x64` `815156cbeb28af68`, `windows-arm64` `5baf441ad3c6db79`), and IR and objects of the four Apple targets and of both wasm32 ones. **With the compiler of the head (a82b9a630) the same again, all twelve: the rule holds for the branch as it stands.** (Also for the third commit, all twelve; for the second, the six libraries.) The compared compilers are `--dev` builds of the branch against the pinned compiler's output; the commit that goes into a pin is to be built by the recipe and compared once more.
- **A failed `mmap` is seen again (42ce8ddaa).** Its answer is narrowed to a 32-bit pointer and was widened back with zeros, so the failure word, all ones, came back as `0x00000000ffffffff` and no comparison with `MAP_FAILED` saw it; the allocator trapped a step later in place of reporting "no memory". That one word now widens to 64-bit all ones, every other address as before (not sign-extended: a 32-bit process maps above 2 GiB). Exactly the 8 `mmap` call sites of the core's IR for `arm64_32` change; 188 of 188 objects (9,252,720 bytes). A test holds it. **The byte rule holds for 42ce8ddaa: all twelve other targets as the pin gives them.** Found on 32-bit ARM under qemu, where it could be run.
- **Windows library hashes follow `windows/pkg/toolchain/cc.sh`.** The archive's members are named by a key that takes the C compiler wrapper's bytes in. Since vulti-blood 3f69f05f changed that file, the pinned compiler itself gives `windows-x64` `6e0bb75c3231c7c2` and `windows-arm64` `37292b2a0ec56e7b` (17,005,624 and 15,862,760 bytes as before); all 188 objects inside are byte for byte those of `815156cbeb28af68` and `5baf441ad3c6db79`. The comparisons from here on are against the pin rebuilt with today's wrapper.
- **The Apple Watch session ran it** (under its emulation, not on a watch; `reports/watch/arm64-32.md` on `vulti-wip/watch-phone`): on a82b9a630 and again on 42ce8ddaa, 23 parts of the core (not `pictures`), 1,778,774 cases, 0 traps, 0 wrong; traps come back as errors without the crash trace; `@scrub` leaves 0 of 200 secret words on the stack where an unmarked function leaves 146 to 148; 2,863 SHA instructions, none a Series 4 lacks (the core has no AES, so that switch is not tried); and the `mmap` mend tried: with the first or second mapping refused, a82b9a630 dies and 42ce8ddaa goes on, 25,000 checks right. Then, with threads and waits in its loader (Linux's, not Apple's), **the 24th part too: `pictures` whole on 42ce8ddaa's `arm64_32` code with the worker pool, 1,684 cases, 0 traps, 0 wrong (4 threads made, 22,740 waits). All 24 parts have run on the `arm64_32` code under emulation: 0 wrong.** The pool's thread entry, which faulted on 32-bit ARM, is safe there by the ABI: clang lets a function use a pointer in x0 as 64 bits and has the caller clear the upper half (that session's reading; a dirty upper half was not tried).
- **The compiler's own wait and wake calls match their declarations (58cbbf012).** They passed the size as `i64 4` on every Darwin target while `arm64_32` declares `i32`; harmless there, but a call that disagreed with its declaration, seen by the Apple Watch session. 61 calls of the core change (16 waits, 45 wakes); 188 of 188 objects, 9,251,612 bytes; the IR was then `02f2774e14c3e8a4`. The Apple Watch session ran that head too: **all 24 parts, `pictures` with the pool among them, 1,780,458 cases, 0 traps, 0 wrong**, and built the same IR byte for byte.
- **A real fault that all of those runs could not show: the clock (826127a61).** On a Mac the watchOS SDK's own assertion says `struct timespec` is 8 bytes on `arm64_32`, `tv_nsec` at 4 (iOS queue, W2). std's record is two 64-bit words. So **with 7db3d8119 or any earlier head every read of `clock_gettime` through std on a real watch is wrong**: the nanoseconds land in the seconds' upper half. The Apple Watch session reproduced it on 7db3d8119 (179 years off, 100 of 100). Its stand-in had filled the real 8-byte record all along; **the runs did not see it because no case looks at a clock**. **For the watch app it changes nothing** (that session's proof): the core's package does not declare the clock, so the compiler refuses a file in it that asks for the time, and the library makes no date; what reads that clock there is the worker pool's watcher, and no call of the watch starts the pool. I had mended the same fault for 32-bit ARM on 30 December and did not carry it over: my miss. Now `clock_gettime` and `nanosleep` go through two stand-ins of the runtime on this target alone. Their emitted text was run under `qemu-arm`, where the record has the same shape: the clock agrees with the system's, a 120 ms sleep measures 120, and the same moment read the old way gives `755344209245243993` seconds. Three calls of the core change; 188 of 188 objects. **Not run on a watch.** Monotonic time (`clock_gettime_nsec_np`, a 64-bit number) was right.
- **The link on a Mac (7db3d8119).** With `--rt-prefix` a static library goes through Apple's `ld -r`, which was told `-arch arm64` for every target. The Apple Watch session found it by reading; the name now follows the target, tested as arguments (22 of 22). On the real Mac (Xcode 27.2, SDK 27.2) that link went through for `arm64_32` with the name changed by hand on 58cbbf012, `libtool` too; 7db3d8119 itself has not been run there. `--lto` for an `arm64_32` static library is refused by name. An `arm64_32` library is linked again on every build, because the proof that would skip it reads 64-bit objects only: slower, not wrong.
- Tests: the files that count targets or pin the runtime's C declarations pass (two expectations moved: the list of declarations that differ on 32 bits, and its fingerprint); in the others only upstream's clang-23 tests fail, the same ones as on 0dda65b3.
- **Nothing was linked and nothing has run.** A watch of that kind is the only place it can run: the simulator is arm64.

What is left, in the order I would do it. Days are of one session; "Mac" means it cannot be decided here.

| | What | Size | Where |
|---|---|---|---|
| 1 | **The runtime's own C declarations. DONE** (7d3aa027c), 17 functions; to be confirmed by the first Mac sitting | done | here; then the Mac |
| 2 | **The processor in the code. DONE** (cfbef15ba). `apple-a12` in the functions' attribute is right: it is LLVM's own name for `apple-s4`. But the compiler took AES and SHA-2 as a default of `apple-m*` alone, so the watch hashed in software; clang 18 enables both for every `apple-` name. Now the core's objects for `arm64_32` have the SHA-1 and SHA-256 instructions (464 `sha256h`, as the LP64 watch's have), and by their mnemonics no instruction the S4 lacks: no dot product, no SHA-3, no SHA-512. Atomics are the S4's own (`casal`, `ldaddal`) | done | here |
| 3 | **The link on a Mac:** `libtool`, `lipo -info`, `otool -hv` (it must say `ARM64_32`), then into the watch app beside the arm64 slice | half a day | Mac |
| 4 | **Records of std that the system fills. THE CLOCK IS DONE** (826127a61: `time_t` is 32 bits there). **Still wrong in std on `arm64_32`, by the Apple Watch session's reading** (`reports/watch/arm64-32.md`; sizes from Apple's public headers, not measured): `kevent64`'s timeout, `stat`, the pair of times for setting a file's, `timeval`, `sigaction`, `stack_t`, the vectors and headers of socket I/O, `termios`. `dirent`, `rlimit`, `kevent64_s` and the thread types are right by the same reading. **The watch's program reaches none of the wrong ones**, so its head is left as it is. Next step, when the branch is next opened: the timeout converted, and the others stopped loudly by name on this target in place of a guess. Before: The watch's library calls 15 C functions (the watch session's list); of those only the clock and the thread key carry a record | 1 to 2 days | Mac: `sizeof` and `offsetof` by clang with the SDK |
| 5 | **The wait:** `os_sync_wait_on_address` is there from watchOS 10.4 as far as I know, which is why the floor is 10.4. To be read in the SDK | an hour | Mac |
| 6 | **The trap path. READ, nothing to change.** The buffer for `_setjmp` is 256 bytes on every Darwin target and the header's is 192 as far as I know (sitting 1 says). The wipe at a trap is emitted for `arm64_32` word for word as for arm64: the thread's block is 64 words of 64 bits on every target, its list's nodes five such words, and an address is made of a word only where it is used | read; the run is the watch's | the watch |
| 7 | **`@scrub` and the clearing of registers on return to C. DONE as far as it can be here** (81d797d6d). The clearing of registers is in the core's code for `arm64_32` as for arm64: x0 to x17, all of v0 to v7 and of v16 on, the upper halves of v8 to v15; it is called in 670 places. **`@scrub` was refused there** ("needs a 64-bit native stack", a rule written for wasm): it is let through now, since the stack's words and the registers are arm64's. A library of seven `@scrub` functions compiles for it, and a wrapper's machine code is the LP64 watch's step for step, with 32-bit loads of the two stack addresses. The core's own sources use no `@scrub`. **Never run** | done; the run is the watch's | here, then the watch |
| 8 | **The crash trace. STUBBED** (a82b9a630): `arm64_32` had arm64's offsets for `sigaction`, `stack_t` and `ucontext_t`, which are not its own; it has none now, by the stubs wasm has. A trap inside an entry still comes back as an error (that is `_setjmp`'s work). **What is lost: a fault of the processor, a stack that runs out among them, is no longer turned into a message; the system ends the app as it would any other.** To do it properly: 3 days after sitting 1 gives the offsets | stubbed | here, then the watch |
| 9 | **A C record by value:** refused now. The watch's 28 entries pass none | 1 to 2 days, when wanted | here, against clang |
| 10 | **Tasks and preemption:** they must compile (they do) and need not be right: no thread starts in a whole phone-and-watch talk | later | |
| 11 | **The proof:** the watch session's cases on the owner's watch; Blood's 32-bit pointer code by itself can be tried before, by the core's cases on wasm32 (the watch session offered) | the watch session's | watch |

**Of the work here, steps 1, 2, 6, 7 and 8 are done or read (30 December); what is left here waits for the Mac:** the records of step 4, the crash trace proper, and whatever sittings 1 and 2 show. Then the watch.

### `armeabi-v7a` (Wear OS watches that run a 32-bit system): the plan

No longer parked (the coordinator, 30 December: the released watch app ships `arm64-v8a` and `armeabi-v7a`, and the bar is the released apps). A second track, behind `arm64_32`. Branch **`vulti/targets-armv7`**, head **756b31799a9c3616898ff731d8482fce194cce8a** (parked, see below): 45c43e623 (the target), 756f8455b (it runs), 80c4c4024 (the clock, sleeps, limits, timed waits, thread entries), a2eb6e0c7 (one line of std, since removed), 785be8afa (a merge of the watch branch, which brings the candidate 565f42c7b), ca6491497 (ARM answers std with AArch64's records and numbers; std is the candidate's again), fbe51aef1 (a merge of the watch branch's 58cbbf012), 756b31799 (the thread-locals in one block). **The byte rule holds for the head and for fbe51aef1:** all twelve other targets as the candidate and the pin give them, and `arm64_32`'s IR as the watch branch's (`02f2774e14c3e8a4`). `std/sys/thread_tests` (10) and the candidate's five comptime tests pass on it.

**State, 30 December, evening: it runs.** All of it under `qemu-arm` 8.2.2 with the static Bionic of the NDK r29 (API 31); no watch and no 32-bit Android system yet.

- **A Blood program runs:** it prints, reads the clock (the host's time to the millisecond) and sleeps 50 ms, measured as 50 to 54.
- **The core's static library builds the ordinary way** (`mac/blood-ffi/build.sh --target android-armv7`): 335 functions, 14,424,524 bytes, `816c3f3bb11b9d26` (android-arm64: 14,097,456). Its C caller links against it with the NDK's clang; no helper is missing, so the 128-bit and 64-bit arithmetic of step 6 is written out by LLVM or served by the NDK's own runtime (`__aeabi_uldivmod`, `__aeabi_uidivmod`, `__aeabi_ldivmod` and the float conversions are the ones it asks for).
- **The core's cases against the Rust, seed 1:** **all 24 parts, 1,780,818 cases, 353,097 with damaged arguments, 0 traps, 0 wrong**, the same counts part by part as `linux-x64`. 23 parts were run on the library of 80c4c4024's compiler; `pictures` (1,684 cases, 240 MB of pixels: two hours under emulation, 2 minutes 40 on x86-64) and again `key`, `items`, `opening`, `pairing` and `reconcile` on the library of a2eb6e0c7's, `816c3f3bb11b9d26`. The merged head 785be8afa gives that same library byte for byte, so the runs stand for it. `items`, `opening`, `pictures` and `reconcile` are the four parts that failed before the thread entries were mended. **The head fbe51aef1 has another library** (`bd8098ef0ff5d04d`, 14,427,560 bytes: the stand-ins of ca6491497), so the parts are being run again on it: **all 24 parts, 1,780,818 cases, 0 traps, 0 wrong.**
- **The core's threads check** (`threads.c`: calls beside a thread that holds the same object), 20 rounds each: on the head's library (a2eb6e0c7), 40 rounds each, all three modes "right", 0 wrong (`-3`, the answer for "the other thread has it", told 85,596 times in `reconcile`, 169 and 20 in `quick`, 58 and 19 in `pairing`). A run of 20 rounds while the machine was full said "nothing was tried" for two modes: no call had met the other thread; that is the check's own guard, not a wrong answer.
- **The clearing of registers on return to C is in the library:** r0 to r3, r12, q0 to q3 and q8 to q15, read in the disassembly, called in 670 places as on arm64. It is written by hand: LLVM's `zero-call-used-regs` clears nothing on 32-bit ARM and says nothing (the function came out as a bare return).
- **The byte rule.** 45c43e623: all twelve other targets as the pin gives them, and `arm64_32`'s IR as the watch branch's. 756f8455b: ten of twelve identical; the two Windows libraries differed in one object, by one trap-site record that carries a source line: two lines added to `std/rt/futex.blood` had moved a later line. 80c4c4024 mends that (std changes by one line and no line of it moves; `windows-x64` is `6e0bb75c3231c7c2` again, `linux-x64` `3c6dd0adde16db99`). 80c4c4024 wrote the line as an `if` expression; a2eb6e0c7 writes it as an early return on the same line, the form that 756f8455b's comparison had already covered. **For the head, a2eb6e0c7, the rule holds: all twelve other targets come out byte for byte as the pin gives them** (the six libraries; IR and objects of the four Apple targets and of both wasm32 ones), and `arm64_32`'s IR is the watch branch's (`770a2dd2dfa5950e`). One comparison in between was void and is not counted: vulti-blood's main moved while it ran (the core's own sources changed at 22:51), so three libraries differed for that reason. The comparisons are now made from a checkout of the core frozen at vulti-blood 6cee705a.

**What running found. None of these was refused by the compiler; each was wrong at run time, which is why this target is not believed before it has run.**

| Fault | Seen as | Mended in |
|---|---|---|
| std passes `mmap` a 64-bit offset; 32-bit Bionic's takes 32 | the allocator's first mapping refused | 756f8455b: `mmap64`, `lseek64`, `pread64`, `pwrite64`, `ftruncate64` by name |
| the futex number was x86-64's, 202, on ARM `getegid32` | that call with a futex's arguments | 756f8455b: a fact of the target (`TARGET_FACT_ARM32`), number 240 |
| 64-bit words through `syscall()` take two registers each | every argument after the first one place off | 756f8455b and 80c4c4024 (also behind the `...`, where only declared operands had been cut) |
| a failed `mmap` not seen (shared with `arm64_32`) | a trap in place of "no memory" | 42ce8ddaa on the watch branch |
| arm64's register-clearing instructions emitted for ARM | 1 of 188 objects did not assemble | 756f8455b, by hand |
| Blood's archive step read 64-bit ELF only | "not a relocatable object" | 756f8455b: `pkg/binfmt` reads ELF32 symbols |
| `time_t`, `long`, `rlim_t` are 4 bytes; std's records hold 64-bit words | the clock read `685708509039555072` for the time and 2,987,227,957,132 ms for a sleep of 50 | 80c4c4024: the runtime's stand-ins for `clock_gettime`, `nanosleep`, `getrlimit` |
| a futex wait with a timeout reads two 32-bit words | (found by reading; the 64-bit call, 422, is not in every kernel a watch runs) | 80c4c4024: a stand-in for `syscall` converts that one record |
| `pthread_create` hands a thread's entry one word; std's entries took two | **a segmentation fault in 3 of 24 parts** (`items`, `opening`, `pictures`: the worker pool started on a garbage address) and no line from a fourth (`reconcile`) | 80c4c4024: the five entries the system calls take and answer one word |
| `getauxval`, `sched_getaffinity`, `pthread_getcpuclockid`, `open` with a path as an address declared with 64-bit words | read in the IR | 80c4c4024 |
| std asks "which processor" to choose record shapes, open flags and system call numbers, and knows two answers; on ARM it fell back to x86-64's | read in the source: `statx` by number 332, `epoll`'s packed record, `O_DIRECTORY` as 65536, all wrong on ARM and none refused | ca6491497: ARM answers with AArch64's model, and the runtime converts what differs (below) |

**How ARM meets std (ca6491497): to std it has AArch64's records and numbers; std itself is not touched.** `epoll_event` and the open flags are the same on both. The runtime's stand-ins, which exist on no other target, do the rest: `syscall` turns the number std passes into ARM's own (futex 98 to 240, `getdents64` 61 to 217, `accept4` 242 to 366, `statx` 291 to 397, `perf_event_open` 241 to 364, `renameat2` 276 to 382, `membarrier` 283 to 389, read from the NDK's headers; from 403 up every processor has the same) and **refuses any other number with `ENOSYS` in place of passing it on**; `fstat`, `stat`, `lstat` and `fstatat` bring the system's record of 104 bytes to AArch64's of 128 (the inode and the three times; the fields between lie in the same places, measured). With that the one line the branch had added to std is gone: **std on this branch is byte for byte the candidate's.** A program built for ARM reads a file's size, inode, mode, device and modification time, lists a folder and reads a file under `qemu-arm` with the same answers as natively.

**The Wear session ran it on a real 32-bit Android's own linker and libc** (785be8afa; Android 13's 32-bit linker, libc, `dlopen`, under qemu-arm 8.2.2, linked by the NDK's clang and lld from the static library): the watch's library of 360 functions, **1,190 recorded watch calls of 22 functions, 0 wrong**; no text relocations, TLS through `__tls_get_addr`. In instructions against the released 32-bit Rust library on the same calls: 0.58 of them in all (`enrollCosigner` 0.60, `cosignUnlock` 0.56, `SessionResponder.new` 0.46; slower in `splitQr` 1.28 and `vaultPublicKey` 1.09, both a few thousand instructions). Then the rest, all on that system: **503,836 cases (`cosign`, `pairing`, `key`, `log`, both seeds), 0 traps, 0 wrong; the phone and a second device on the Rust with the watch on Blood, all 32-bit, 3,360 checks of 30 kinds, 0 wrong; `threads.c` 40 rounds, three modes right; its memory search for the watch's three parts: nothing left behind, nothing on the stack, no pieces in registers** (its wrapper for 32-bit ARM is new and finds a value planted on the stack and one in a vector register). Not run by it on 32 bits: constant time, a package on a device, Blood's own shared-library step.

**No longer parked (the coordinator, 1 January): it is in `vulti/next-pin`, see "After the pin". What follows is of 31 December.** PARKED then: **`android-armv7` and its speed are off the critical path.** The branch stands at **756b31799a9c3616898ff731d8482fce194cce8a**, one commit after fbe51aef1: the runtime's hot thread-locals are members of one block on this target, so that a function pays one `__tls_get_addr` and not one for each variable (3,506 calls in the core become 1,868; `__blood_export_enter` 10 to 1). The Wear session measured it on Android 13's 32-bit libc: **every call of the watch is at or under the Rust in instructions, but for `packSummary`'s one-time first call**; 1,190 recorded calls, 0 wrong. The byte rule holds for it, all twelve other targets. Its own parts under qemu: all 24, 1,780,818 cases, 0 traps, 0 wrong. Run on it since: `threads.c` under qemu, three modes right (the `quick` mode said "nothing was tried" once, when run beside the other two; alone it is right at 40 and at 200 rounds); by the Wear session on Android 13's 32-bit libc 504,564 cases, 3,360 checks between two devices, the threads and the memory search: 0 wrong. The branch does not have the watch branch's 7db3d8119 and 826127a61 (it needs neither).
**Not pushed:** a 32-bit path for 64-bit divisions whose numbers are small. The library built with it answered one part right; its own test does not compile yet, and by the Wear session's count no call needs it.

**The system's records on 32-bit ARM, measured** (a C file with the NDK's headers, run under qemu, beside arm64's): `long`, `size_t`, `off_t`, `time_t`, `pthread_t`, `rlim_t`, `sigset_t` 4 bytes (8); `struct timespec` 8 with nanoseconds at 4 (16, at 8); `struct rlimit` 8 (16); `struct iovec` 8 (16); `struct stat` 104 with `st_ino` at 96 and the times at 72, 80, 88 (128; 8; 72, 88, 104); `struct sigaction` 16 with the handler first (32, flags first); `stack_t` 12 (24); `ucontext_t` 744 (4,560); `cpu_set_t` 4 (128); `pthread_attr_t` 24 (56); `jmp_buf` 256 (256); `epoll_event` 16 with the data at 8, `pollfd`, `utsname`, `siginfo_t` as on arm64.

**What is left for ARM.**
- **Records not yet converted:** `sigaction`, `sigaltstack`, `sigprocmask` and the signal handlers' own arguments (they serve a program's terminal and the crash trace, which is a stub here as on `arm64_32`); `iovec` and `msghdr` (vectored and socket I/O: 8-byte entries on ARM where std writes 16); `fstatfs`, which the stand-in refuses. The library asks for none of them; a program that reaches one gets a wrong answer for the signal and vector records, not a refusal. Step 3's rest.
- **`@scrub` is refused on ARM** ("needs a 64-bit native stack"), not skipped: its frame-wiping lines are to be written for ARM (step 5). The core names no `@scrub` function of its own; std's are behind it.
- **A C record by value** is refused, as on `arm64_32`.
- **A program** (not a library) still goes through `--emit ir` and the NDK's clang: Blood's link step for programs reads 64-bit ELF only.
- **Constant time** (step 7): looked at for 15 of the watch's calls, those that hold a secret; no leak of one found; the section below says how and what that does not cover.
- **A real 32-bit Android** and a watch: the Wear session's.

It is a larger case than `arm64_32`: another instruction set, not only another pointer width. What exists is the owner's patch (`reports/fork/armv7/work-in-progress.patch` on `vulti-wip/targets`, 47 files, 289 lines), with nine faults listed in `../armv7.md`. It applies to 0.0.25 and **not to 0.0.27** (15 places, most where upstream's `TargetSpec` replaced what it edits), and no program was ever made with it. It is read as a list of places, not merged.

**One thing to decide first: it should stand on `vulti/targets-watch`, not on the bare pin.** The 32-bit forms of the system's calls (`mmap`, `dlsym`, `sysconf` and the rest) and the refusal of a C record by value are written there; on 0dda65b3 they would be written twice. Then armv7 cannot go into a pin without `arm64_32`. I begin it that way unless told otherwise.

| | What | Days | Shown by |
|---|---|---|---|
| 1 | **The target. DONE** (45c43e623, 756f8455b): `android-armv7`, `armv7-unknown-linux-androideabi31`. A third processor beside arm64 and x86-64: about 100 places in 23 files of the compiler choose by processor and must each say what ARM gets; the table rows as `android-x64` got them; data layout, errno, the NDK's files for it; C convention `Aapcs32`, a C record by value refused at first | 2 to 3 | the compiler builds; a "hello" runs under `qemu-arm` with the NDK's static Bionic |
| 2 | **Calls to the system. DONE** (756f8455b, 80c4c4024): 64-bit numbers through `syscall()` take two registers each on ARM, so std's calls there (the futex among them) need 32-bit forms; ARM's own system call numbers; the old futex call's 32-bit time | 2 to 3 | the lock and the wait run under qemu |
| 3 | **Records the system fills. IN PART** (80c4c4024: the clock, sleep, limits, the futex's time; ca6491497: `stat` and the numbers; the signal and vector records are left): `stat`, `dirent`, `epoll_event` (16 bytes on ARM, the data at 8), `timespec`, `sigaction`, by clang's `sizeof` and `offsetof` with the NDK | 2 | a C file, as sitting 1 does for Apple; here it can be run |
| 4 | **The runtime:** the `_setjmp` buffer, thread-locals, the stack probe, 64-bit atomics (ARMv7 has them; to be seen in the code), the crash trace as a stub | 2 | a trap on purpose comes back as an error under qemu |
| 5 | **The wipes. IN PART** (756f8455b: the registers on return to C; `@scrub` is left and refused meanwhile): `@scrub` and the clearing of registers on return to C have x86-64 and arm64 lines only. ARM's are to be written by hand (r0 to r3, r12, the vector registers), as the fork session noted: LLVM has nothing for it there and would say nothing. The wipe at a trap works in 64-bit words and should serve | 3 | the fork's scrub tests for ARM, and a search of the stack after a call, under qemu |
| 6 | **128-bit and 64-bit arithmetic on a 32-bit processor. ANSWERED: the core links, no helper is missing.** The core's own sources name no 128-bit number, but its IR multiplies in 128 bits 43 times (std's wide multiply) and never divides. LLVM must write those out in 32-bit steps; whether it does without a helper that the NDK lacks is the first thing qemu will say | 1, or more if a helper is missing | the core links |
| 7 | **Constant time, anew and harder.** Every 64-bit add, compare and select becomes several 32-bit instructions, and LLVM may make a branch of a carry or a compare. The marks in the source (`@constant_time`) still hold; the machine code must be read again for this processor, as rule 5 says for any new code | 3, then the library session's reading | the Wear session's plugin on the armv7 code |
| 8 | **The core proved:** the Mac library for `android-armv7`, all 24 parts against the Rust under `qemu-arm`, as for the other Androids | 1 | counts, 0 wrong |
| 9 | **Speed:** field arithmetic in 64-bit limbs on 32 bits is several times slower by its nature; whether any call falls behind the Rust built for the same watch is not known | the Wear session's | its table |

**About three weeks was the guess; steps 1, 2 and 6 took a day once it could be run.** What is left is steps 3's rest, 4, 5's `@scrub`, 7, 8 on a real system, 9.

**What the Wear session has supplied (30 December):** the list of C functions its arm64 library asks for (all of those found above are in it; it adds `fstat`, `strncmp`, the `pthread_mutex_*` and `pthread_once` of its own C layer); NEON may be assumed (the released app's 32-bit Rust library is itself marked NEON; no watch could be asked); `minSdk` is 33, so API 31 here is below the floor; it holds Android 13's 32-bit linker and libraries and qemu-arm with an instruction counter, and its recorded calls play there on the released 32-bit Rust library (1,495 calls, 0 wrong). It offers to run this core for a named commit: the merged head below, once pushed.

**What was asked of it:**
- **Which watches:** `adb shell getprop ro.product.cpu.abilist` of a watch people own, and whether NEON may be taken for granted (the NDK's default for `armeabi-v7a` says yes; the processor floor follows it unless a watch says no).
- **The 32-bit system to run under:** for arm64 it ran the library under emulation with Android 13's own libc; the same for `armeabi-v7a` (the linker and libraries of a 32-bit image), so that the proof is not only the NDK's static Bionic.
- **Its checks with the ABI as a parameter:** `wear/lib.sh` takes it already; the recorded calls and the Rust's answers for them, built for `armeabi-v7a` too, for the speed table.
- **The list of C functions its library asks the system for,** as the Apple Watch session gave for its own: it says which of steps 2 and 3 matter first.

**To run it again** (the compiler as under "To do it again", built from `vulti/targets-armv7` fbe51aef1; `ANDROID_NDK_HOME` the NDK r29; `qemu-arm` is Ubuntu 24.04's `qemu-user` 8.2.2):

```sh
w=""; for d in mac/blood-ffi/for-tests/*/; do w="$w --with $d"; done
sh mac/blood-ffi/build.sh $w --target android-armv7 -o OUT
N=$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin
$N/armv7a-linux-androideabi31-clang -static -O2 -IOUT mac/blood-ffi/test.c OUT/libvulti_blood.a -o OUT/test -lm -ldl
vb-mac-cases 1 1 key | qemu-arm OUT/test          # each of the 24 parts; `pictures` takes about two hours
$N/armv7a-linux-androideabi31-clang -static -O2 -IOUT mac/blood-ffi/threads.c OUT/libvulti_blood.a -o OUT/threads -lm -ldl
ROUNDS=40 qemu-arm OUT/threads reconcile          # and quick, pairing with their inputs, as threads.sh makes them
```

### `armeabi-v7a`: does what a call does depend on a secret? (31 December, 756b31799)

**No branch, table look-up or division on a secret was found in the 15 functions of the watch that were looked at, beyond what the arm64 build does too.** Everything that differed was read and named. It is one reader's look at 33 to 273 calls of each function and seed, not a proof and not a review by a cryptographer.

How: the Wear session's look (`checks/wear/ct/`) moved to 32-bit ARM. A plugin of qemu-arm 8.2.2 counts how often each instruction runs and where it reads or writes on the stack and in the image; calls that have everything public the same (function, lengths, shape) must agree. Library `66f81125d1f697a5`, the frozen core, seeds 1 and 2, linked with the NDK's static libc.

| Looked at | Result |
|---|---|
| Answers | seed 1: 162 + 208 + 806 cases; seed 2: 161 + 208 + 818; 0 wrong, 0 traps |
| `cosignUnlock`, the same challenge for every share | 33 calls on each seed: **no instruction differs**, and no length given to the C library |
| Divisions (`__aeabi_uldivmod` and the three others), numbers recorded by caller | none in the core differs but the growth of buffers; those seen at first were Android's allocator's |
| `memcpy`, `memset`, `memcmp`, `memchr`, lengths recorded by caller | they differ only where a refusal, the order of ids or public texts do |
| Two leaks planted in the P-256 multiplication | both found (75 and 65 instructions) |

What differs beyond the Wear session's own list, and why:
- `p256.decode`, `p384.decode`: one jump by the first byte of an encoded public point; the source says "VARIABLE TIME: the bytes are public". It is also what makes a third way in `openEnrollPartFinish`: one try, one try with the other first byte, two tries. **One try or two tells one bit of the shared point** (whether its y is odd). That is in the source (`open_with_x`, "as in Rust, the even point is tried first"), and on arm64 and in the Rust alike.
- `SessionResponder.complete` on seed 2: the P-256 check of the other side's signature runs or does not. All three calls of that kind are refusals with the same answer (9): the time tells whether the finish message fell at its tag or at its signature.
- `keyShareToBytes` on seed 2: `push_u64` reads its table of digits at another place: the epoch, 90 in one share and 36 in the other, no secret.
- `keyShareFromBytes` on seed 2: `dlsym` and `memchr` from the runtime's set-up, once in a process.

**The pinned compiler's arm64 library under the same look, with the same cases: seed 1 nothing unexplained, seed 2 the same three leftovers.** They come from the source and the cases, not from ARM code. The Wear session's list lacks them because it was read on other cases.

The 15: the four of `cosign` (`enroll_cosigner`, `cosign_unlock`, `open_enroll_part_begin`, `open_enroll_part_finish`), `key_share_from_bytes`, `_to_bytes`, `_device_id`, `_epoch`, `session_responder_new_begin`, `_new_sign`, `_new_end`, `_response`, `_complete`, `secure_session_seal`, `secure_session_open`.

**Not covered:** `key_share_vault_public_key` and `secure_session_peer_identity`, which the Wear session's script names too: too few of their calls are in the cases for the look to say anything (what they return is public); the watch's calls that hold no secret, and all other entries of the core; Android's own libc (the static one stood in, with a plain allocator without division); addresses on the heap, of which only the number of accesses is compared; time itself, and whether a real 32-bit core multiplies in the same time for all numbers. The look must be made again for any new compiler or core.

To do it again: `checks/wear/ct/` as it is, with these changes. qemu-arm must be built with plugins (Ubuntu's package has none): source 8.2.2 from Ubuntu, `configure --target-list=arm-linux-user --enable-plugins --disable-system --disable-tools --disable-docs --disable-werror --disable-install-blobs`; `orig.tar.xz` SHA-256 `5e692dd20950a819ff6550cd3974e00319a93f47c0a15f808c58df1a9e4d2478`. `gcc -O2 -shared -fPIC -IQEMU/include/qemu $(pkg-config --cflags glib-2.0) plugin32.c -o plugin.so`; the paths in the scripts are this machine's.

<details><summary>plugin32.c, accepted-arm.txt (what changes), arm.sh, alloc.c, and the recorder of lengths and divisions (armlibc.sh, libc.c, who.py)</summary>

```diff
--- plugin.c
+++ plugin32.c
@@ -23,0 +24 @@
+    else place[(uintptr_t)who] += 0x9e3779b97f4a7c15ull;      /* heap: only that it was touched; ARM can skip a load or store by condition, without a branch */
@@ -70,0 +72 @@
+    a1 = (uint32_t)a1; a2 = (uint32_t)a2; a3 = (uint32_t)a3; a4 = (uint32_t)a4; /* a 32-bit guest: words arrive sign-extended */

--- accepted.txt
+++ accepted-arm.txt
@@ -6,2 +5,0 @@
-__aarch64_(cas|ldset|ldadd|swp).*            the counts of the same
-__CortexA53843419_.*                         the linker's own detour for a fault of the Cortex-A53, inside functions of this list
@@ -18,0 +17,5 @@
+__wrap_.*|ct_get   the look's own allocator
+pthread_mutex_(lock|unlock)   the look's own allocator's lock
+__tls_get_addr   where the block of thread-locals is; no value goes in
+(__memcpy_a15|memset_a15|memset|__aeabi_mem(set|clr)[48]?|__ARMv7ABSLongThunk_memset)   lengths: judged by caller, who.py
+vulti_mac_key_shares\.(p256|p384)\.decode@1   the jump by the first byte of an encoded public point ("VARIABLE TIME: the bytes are public" in its source)
```
```sh
#!/bin/sh
# arm.sh LIBDIR WORK [ACCEPTED]: checks/wear/ct over the android-armv7 library, under qemu-arm with plugins
V=/home/user/vulti-blood/checks/wear/ct F=/opt/prove/vb-frozen core=$1 w=$2 acc=${3:-/opt/prove/ct/accepted-arm.txt}; mkdir -p $w; rm -f $w/bad*
B=/opt/ndk/android-ndk-r29/toolchains/llvm/prebuilt/linux-x86_64/bin
python3 $V/ct.py driver $F/mac/blood-ffi/test.c $w/driver.c && sed -i 's/(kind_ & 0xffffff) << 9/(kind_ \& 0x3fffff) << 9/' $w/driver.c && grep -q 0x3fffff $w/driver.c || exit 2
$B/armv7a-linux-androideabi31-clang -static -O2 -w -I$core -I$F/mac/blood-ffi $w/driver.c /opt/prove/ct/alloc.c $core/libvulti_blood.a -Wl,--wrap=malloc,--wrap=free,--wrap=calloc,--wrap=realloc,--wrap=posix_memalign -o $w/driver -lm -ldl || exit 2
one() { p=$1; shift
  python3 -I $V/pick.py /opt/prove/cases.$p.${SEED:-1} 40 $w/$p.in "$@" > /dev/null
  CT_OUT=$w/$p.report /opt/qsrc/b/qemu-arm -plugin /opt/prove/ct/plugin.so $w/driver < $w/$p.in > $w/$p.log 2>&1 || { tail -4 $w/$p.log; echo x > $w/bad.$p; }
  { grep ' cases, ' $w/$p.log; grep -E '^op' $w/$p.log | while read -r _ k n; do case " $* " in *" $n "*) ;; *) continue ;; esac
    [ $n != cosign_unlock ] || continue
    if [ $n = open_enroll_part_finish ]; then printf '%s (one or two tries known): ' $n; CT_TWO=1 CT_KIND=$k python3 -I $V/ct.py read $w/driver $w/$p.report $B/llvm-nm > $w/$p.said || echo x > $w/bad.$p; head -1 $w/$p.said; continue; fi
    printf '%s: ' $n; CT_KIND=$k python3 -I $V/ct.py read $w/driver $w/$p.report $B/llvm-nm $acc > $w/$p.$n.said; r=$?; head -1 $w/$p.$n.said; [ $r = 0 ] || { grep '^?' $w/$p.$n.said; echo x > $w/bad.$p; }
  done
  [ $p != cosign ] || { printf 'cosign_unlock, one challenge for every share: '; CT_KIND=511 python3 -I $V/ct.py read $w/driver $w/$p.report $B/llvm-nm $acc > $w/$p.x.said; r=$?; head -1 $w/$p.x.said; [ $r = 0 ] || { grep '^?' $w/$p.x.said; echo x > $w/bad.$p; }; }
  } > $w/$p.out 2>&1; }
one cosign open_enroll_part_begin enroll_cosigner cosign_unlock open_enroll_part_finish &
one key key_share_from_bytes key_share_to_bytes key_share_device_id key_share_epoch key_share_vault_public_key &
one pairing session_responder_new_begin session_responder_new_sign session_responder_new_end session_responder_response session_responder_complete secure_session_seal secure_session_open secure_session_peer_identity &
wait; cat $w/cosign.out $w/key.out $w/pairing.out; ls $w/bad.* > /dev/null 2>&1 && echo UNEXPLAINED || echo "nothing unexplained"
```
```c
/* The core's allocator for the constant-time look: powers of two, last freed first given, on memory outside the image; no division. */
#include <stdint.h>
#include <string.h>
#include <errno.h>
#include <sys/mman.h>
#include <pthread.h>
static pthread_mutex_t L = PTHREAD_MUTEX_INITIALIZER; static uint8_t *at, *end; static void *freed[32];
static void *ct_get(size_t n) { int c = 4; while (((size_t)1 << c) < n) c++; pthread_mutex_lock(&L); void *p = freed[c];
  if (p) freed[c] = *(void **)p; else { size_t s = ((size_t)1 << c) + 64; if ((size_t)(end - at) < s) { size_t m = s > (32u << 20) ? s : 32u << 20; at = mmap(0, m, 3, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0); end = at + m; }
    at = (uint8_t *)(((uintptr_t)at + 63) & ~(uintptr_t)63); p = at + 0; if (end - at < (long)(s)) { at = end; pthread_mutex_unlock(&L); return ct_get(n); } at += ((size_t)1 << c); ; }
  pthread_mutex_unlock(&L); return p; }
/* the class is kept in a 64-byte head before each block */
void *__wrap_malloc(size_t n) { uint8_t *p = ct_get(n + 64); *(size_t *)(p + 32) = n + 64; return p + 64; }
void __wrap_free(void *v) { if (!v) return; uint8_t *p = (uint8_t *)v - 64; size_t n = *(size_t *)(p + 32); int c = 4; while (((size_t)1 << c) < n) c++; pthread_mutex_lock(&L); *(void **)p = freed[c]; freed[c] = p; pthread_mutex_unlock(&L); }
void *__wrap_calloc(size_t a, size_t b) { uint64_t n = (uint64_t)a * b; if (n >> 31) return 0; void *p = __wrap_malloc((size_t)n); memset(p, 0, (size_t)n); return p; }
void *__wrap_realloc(void *v, size_t n) { if (!v) return __wrap_malloc(n); size_t o = *(size_t *)((uint8_t *)v - 32) - 64; void *p = __wrap_malloc(n); memcpy(p, v, o < n ? o : n); __wrap_free(v); return p; }
int __wrap_posix_memalign(void **o, size_t al, size_t n) { if (al > 64) return EINVAL; *o = __wrap_malloc(n); return *o ? 0 : ENOMEM; }
```
```sh
#!/bin/sh
# arm.sh LIBDIR WORK [ACCEPTED]: checks/wear/ct over the android-armv7 library, under qemu-arm with plugins
V=/home/user/vulti-blood/checks/wear/ct F=/opt/prove/vb-frozen core=$1 w=$2 acc=${3:-/opt/prove/ct/accepted-arm.txt}; mkdir -p $w; rm -f $w/bad*
B=/opt/ndk/android-ndk-r29/toolchains/llvm/prebuilt/linux-x86_64/bin
python3 $V/ct.py driver $F/mac/blood-ffi/test.c $w/driver.c && sed -i 's/(kind_ & 0xffffff) << 9/(kind_ \& 0x3fffff) << 9/' $w/driver.c && sed -i -E 's/^static int run\(void\) \{/void ct_libc(int, uint64_t);\n&/; s/syscall\(SYS_getpriority, 4301, ([^;]*)\);/{ ct_libc(1, (uint64_t)(\1)); syscall(SYS_getpriority, 4301, \1); }/; s/syscall\(SYS_getpriority, 4302\);/{ syscall(SYS_getpriority, 4302); ct_libc(0, 0); }/' $w/driver.c && grep -q 0x3fffff $w/driver.c || exit 2
$B/armv7a-linux-androideabi31-clang -static -O2 -w -I$core -I$F/mac/blood-ffi $w/driver.c /opt/prove/ct/alloc.c -marm /opt/prove/ct/libc.c $core/libvulti_blood.a -Wl,--wrap=malloc,--wrap=free,--wrap=calloc,--wrap=realloc,--wrap=posix_memalign,--wrap=memcpy,--wrap=memmove,--wrap=memset,--wrap=memcmp,--wrap=memchr,--wrap=__aeabi_memcpy,--wrap=__aeabi_memcpy4,--wrap=__aeabi_memcpy8,--wrap=__aeabi_memmove,--wrap=__aeabi_memmove4,--wrap=__aeabi_memmove8,--wrap=__aeabi_memset,--wrap=__aeabi_memset4,--wrap=__aeabi_memset8,--wrap=__aeabi_memclr,--wrap=__aeabi_memclr4,--wrap=__aeabi_memclr8,--wrap=__aeabi_uidiv,--wrap=__aeabi_uidivmod,--wrap=__aeabi_uldivmod,--wrap=__aeabi_ldivmod -o $w/driver -lm -ldl || exit 2
one() { p=$1; shift
  python3 -I $V/pick.py /opt/prove/cases.$p.${SEED:-1} 40 $w/$p.in "$@" > /dev/null
  CT_OUT=$w/$p.report /opt/qsrc/b/qemu-arm -plugin /opt/prove/ct/plugin.so $w/driver < $w/$p.in > $w/$p.log 2>&1 || { tail -4 $w/$p.log; echo x > $w/bad.$p; }
  { grep ' cases, ' $w/$p.log; grep -E '^op' $w/$p.log | while read -r _ k n; do case " $* " in *" $n "*) ;; *) continue ;; esac
    [ $n != cosign_unlock ] || continue
    if [ $n = open_enroll_part_finish ]; then printf '%s (one or two tries known): ' $n; CT_TWO=1 CT_KIND=$k python3 -I $V/ct.py read $w/driver $w/$p.report $B/llvm-nm > $w/$p.said || echo x > $w/bad.$p; head -1 $w/$p.said; continue; fi
    printf '%s: ' $n; CT_KIND=$k python3 -I $V/ct.py read $w/driver $w/$p.report $B/llvm-nm $acc > $w/$p.$n.said; r=$?; head -1 $w/$p.$n.said; [ $r = 0 ] || { grep '^?' $w/$p.$n.said; echo x > $w/bad.$p; }
  done
  [ $p != cosign ] || { printf 'cosign_unlock, one challenge for every share: '; CT_KIND=511 python3 -I $V/ct.py read $w/driver $w/$p.report $B/llvm-nm $acc > $w/$p.x.said; r=$?; head -1 $w/$p.x.said; [ $r = 0 ] || { grep '^?' $w/$p.x.said; echo x > $w/bad.$p; }; }
  } > $w/$p.out 2>&1; }
one cosign open_enroll_part_begin enroll_cosigner cosign_unlock open_enroll_part_finish &
one key key_share_from_bytes key_share_to_bytes key_share_device_id key_share_epoch key_share_vault_public_key &
one pairing session_responder_new_begin session_responder_new_sign session_responder_new_end session_responder_response session_responder_complete secure_session_seal secure_session_open secure_session_peer_identity &
wait; cat $w/cosign.out $w/key.out $w/pairing.out; ls $w/bad.* > /dev/null 2>&1 && echo UNEXPLAINED || echo "nothing unexplained"
```
```c
/* Who asks libc to copy, clear, compare or search, and how much: per caller, the lengths of one marked call against the first of its kind. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
typedef struct { uint32_t who; uint32_t calls; uint64_t mix; } C; enum { N = 1024, KN = 4096 };
static C now[N]; static int on; typedef struct { uint64_t kind; C *c; } K; static K k[KN]; static int kn; static struct { uint32_t op, who; } told[4096]; static int tn;
static void note(void *lr, size_t n) { if (!__atomic_load_n(&on, __ATOMIC_SEQ_CST)) return; uint32_t w = (uint32_t)(uintptr_t)lr, i = (w >> 2) & (N - 1); while (now[i].who && now[i].who != w) i = (i + 1) & (N - 1);
  now[i].who = w; now[i].calls++; now[i].mix = (now[i].mix ^ n) * 0x9e3779b97f4a7c15ull + (now[i].mix >> 29); }
static const C *find(const C *t, uint32_t w) { uint32_t i = (w >> 2) & (N - 1); while (t[i].who && t[i].who != w) i = (i + 1) & (N - 1); return &t[i]; }
static void tell(uint32_t op, uint32_t w) { for (int i = 0; i < tn; i++) if (told[i].op == op && told[i].who == w) return; if (tn < 4096) { told[tn].op = op; told[tn++].who = w; fprintf(stderr, "libc %u %x\n", op, w); } }
void ct_libc(int start, uint64_t kind) { static uint64_t cur; if (start) { memset(now, 0, sizeof now); cur = kind; __atomic_store_n(&on, 1, __ATOMIC_SEQ_CST); return; }
  __atomic_store_n(&on, 0, __ATOMIC_SEQ_CST); int i = 0; while (i < kn && k[i].kind != cur) i++;
  if (i == kn) { if (kn == KN) return; k[kn].kind = cur; k[kn].c = malloc(sizeof now); memcpy(k[kn++].c, now, sizeof now); return; }
  for (int j = 0; j < N; j++) { const C *a = &now[j], *b = &k[i].c[j]; if (a->who) { const C *o = find(k[i].c, a->who); if (o->calls != a->calls || o->mix != a->mix) tell(cur & 511, a->who); } if (b->who && !find(now, b->who)->who) tell(cur & 511, b->who); } }
#define LR __builtin_return_address(0)
#define CPY(name) void *__real_##name(void *, const void *, size_t); void *__wrap_##name(void *d, const void *s, size_t n) { note(LR, n); return __real_##name(d, s, n); }
CPY(memcpy) CPY(memmove) CPY(__aeabi_memcpy) CPY(__aeabi_memcpy4) CPY(__aeabi_memcpy8) CPY(__aeabi_memmove) CPY(__aeabi_memmove4) CPY(__aeabi_memmove8)
#define SET(name) void __real_##name(void *, size_t, int); void __wrap_##name(void *d, size_t n, int c) { note(LR, n); __real_##name(d, n, c); }
SET(__aeabi_memset) SET(__aeabi_memset4) SET(__aeabi_memset8)
#define CLR(name) void __real_##name(void *, size_t); void __wrap_##name(void *d, size_t n) { note(LR, n); __real_##name(d, n); }
CLR(__aeabi_memclr) CLR(__aeabi_memclr4) CLR(__aeabi_memclr8)
void *__real_memset(void *, int, size_t); void *__wrap_memset(void *d, int c, size_t n) { note(LR, n); return __real_memset(d, c, n); }
int __real_memcmp(const void *, const void *, size_t); int __wrap_memcmp(const void *a, const void *b, size_t n) { note(LR, n); return __real_memcmp(a, b, n); }
void *__real_memchr(const void *, int, size_t); void *__wrap_memchr(const void *a, int c, size_t n) { note(LR, n); return __real_memchr(a, c, n); }
/* the divisions that the processor has no instruction for: the numbers themselves, since how long they take depends on them */
typedef struct { uint64_t q, r; } UL; uint32_t __real___aeabi_uidiv(uint32_t, uint32_t); uint32_t __wrap___aeabi_uidiv(uint32_t a, uint32_t b) { note(LR, a ^ b * 0x9e3779b1u); return __real___aeabi_uidiv(a, b); }
uint64_t __real___aeabi_uidivmod(uint32_t, uint32_t); uint64_t __wrap___aeabi_uidivmod(uint32_t a, uint32_t b) { note(LR, a ^ b * 0x9e3779b1u); return __real___aeabi_uidivmod(a, b); }
void ct_div(void *lr, uint32_t *a) { note(lr, a[0] ^ a[1] * 0x9e3779b1u ^ a[2] * 0x85ebca6bu ^ a[3] * 0xc2b2ae35u); }
__asm__(".arm\n.global __wrap___aeabi_uldivmod\n.type __wrap___aeabi_uldivmod,%function\n__wrap___aeabi_uldivmod:\n push {r0-r3,r12,lr}\n mov r0,lr\n mov r1,sp\n bl ct_div\n pop {r0-r3,r12,lr}\n b __real___aeabi_uldivmod\n"
 ".global __wrap___aeabi_ldivmod\n.type __wrap___aeabi_ldivmod,%function\n__wrap___aeabi_ldivmod:\n push {r0-r3,r12,lr}\n mov r0,lr\n mov r1,sp\n bl ct_div\n pop {r0-r3,r12,lr}\n b __real___aeabi_ldivmod\n");
```
```python
# who.py WORK: the callers whose lengths (or divided numbers) differed, by function of the core
import subprocess,bisect,re,sys,collections
w=sys.argv[1]; B='/opt/ndk/android-ndk-r29/toolchains/llvm/prebuilt/linux-x86_64/bin/'
nm=[l.split(None,2) for l in subprocess.run([B+'llvm-nm','-n',w+'/driver'],capture_output=True,text=True).stdout.splitlines()]
syms=[(int(f[0],16),f[2]) for f in nm if len(f)==3 and f[1] in 'tT' and not f[2].startswith('$')]; at=[a for a,_ in syms]
d=subprocess.run([B+'llvm-objdump','-d','--no-show-raw-insn',w+'/driver'],capture_output=True,text=True).stdout
target=dict((int(m[1],16),m[2]) for m in re.finditer(r'^ *([0-9a-f]+):\s+blx?\S*\s+0x[0-9a-f]+ <([^>]*)>',d,re.M))
out=collections.defaultdict(set)
for p in ('cosign','key','pairing'):
    ops=dict(l.split()[1:3] for l in open(f'{w}/{p}.log') if l.startswith('op ')); ops['511']='cosign_unlock across shares'
    for l in open(f'{w}/{p}.log'):
        if l.startswith('libc '):
            _,op,a=l.split(); a=int(a,16); n=re.sub(r'\$[0-9a-f]{16,}.*$','',syms[bisect.bisect_right(at,a)-1][1]); out[n,target.get(a-4,'?').replace('__wrap_','')].add(ops.get(op,op))
for (n,t),o in sorted(out.items()): print(f'{n} -> {t}: {", ".join(sorted(o))}')
```
</details>

### The arm64 fault in `EmergencyKey.fromPicture`: the library's own witness

The core re-proof session saw a segmentation fault under qemu in or after this call on a 2048x2048 picture. The Wear session located it in the test's own reader of `/proc/self/maps`. My part was the library by itself: **30 of 30 runs clean**, each four such calls of 16 MB through `test.c` on its 512 KiB stack, the pinned `linux-arm64` library (`4f4b3a9cbc8b7ddd`), qemu-aarch64 8.2.2, core dumps on: 120 calls, 0 traps, 0 wrong. And from the source (`std/rt/sync.blood`): a pool thread above the target count retires after 5 s without work (`CARRIER_IDLE_NS`), its thread ends and libc gives its 8 MiB stack back, so a range read from the map can be gone when it is read.

### After the pin: `vulti/next-pin`, the head for the next one (1 January)

**`vulti/next-pin` of `vultisig/blood`, new, head 0456e1ffad4a26fc4ce0a2c495b9b1c261ff3489.** It is the pin 565f42c7b with both 32-bit watch targets, `android-armv7` and `arm64_32`. The pin has neither.
It is one merge, 841dc95fe (`vulti/targets-armv7` 756b31799 with `vulti/targets-watch` 826127a61), and one commit that mends a fault of mine. Nothing was rewritten and std is the pin's. Against the pin: 51 files, 943 lines more, 109 fewer.
Three files conflicted. `llvm_unit_rt.blood` and `llvm_wasm32_tests.blood` keep both sides. `runtime/libc.blood` keeps both tables of stand-ins, and the code for the 32-bit `timespec` is written once for both (`write_timespec32_pair`).

**The fault, 0456e1ffa: since 756b31799 no armv7 *program* compiled** ("the runtime does not define thread-local @__blood_export_err"). The block of thread-locals asked for seven members that only a library's runtime has. The library was never affected, and it is all the watch app uses. Now a program compiles, prints its answer under `qemu-arm`, and an index out of range ends it with 101. It is linked from its IR with the NDK's clang, as before: the compiler does not link an armv7 program itself. **Do not pin 841dc95fe.**

Built by the recipe of `compiler.md` from a fresh checkout: `c72a8efbe6b1e0aa2d0cd1317aa5f84b815ba2029e6486d8f9887f239983c5d6`, 51,431,168 bytes, `blood 0.0.27 (#21b0219e, store vintage #b6a0044a)`; built twice here, the same bytes. Its std store: `42c1e878051ae8a112e192225d6db7ed0b00f5a7b49f25a511fce4c5059c38b9`.
(841dc95fe's compiler was `c087ded38bfbb451b61cc703fa9a238b3de77498b0825b3bc11ab8ed63e8a91e`. The runs below were made on its libraries; 0456e1ffa gives all of them again byte for byte, the 32-bit ones too, so the runs stand.)

**Left out:** `vulti/scrub-vl` 5b5f221a7 (below) and upstream's releases after v0.0.27. `scrub-vl` changes the x86-64 code, upstream's releases were not tried; either would ask for the re-proof again.

#### The other targets: byte for byte the pin's

Today's core (this repository at 3f00e26d3, 339 functions, with the two test folders), built by the pin's compiler and by this one. **13 targets, 0 differ.**

| Target | What was compared | SHA-256, both |
|---|---|---|
| `linux-x64` | library, 14,274,442 bytes | `4035d24fbbf61dcb` |
| `linux-arm64` | library, 14,006,962 | `eea8393fc7ecfbc1` |
| `android-arm64` | library, 14,251,802; with the NDK's clang 14,209,634 | `94e693a1be27e390`; `d4ee229a7598c86e` |
| `android-x64` | library, 14,262,186; with the NDK's clang 14,234,330 | `8be786031adc9ea1`; `4f0a58cfe74b2d9b` |
| `windows-x64` | library, 17,131,566 | `f2ceecfbecbb7282` |
| `windows-arm64` | library, 15,983,664 | `b1a79e78ea221554` |
| `macos-arm64` | IR, 190 files, and clang 18's objects of it | `43c91d63ced9bbe7` |
| `ios-arm64` | the same | `12483693019e2a1d` |
| `ios-sim-arm64` | the same | `e82e9e95cd760a81` |
| `watchos-arm64` | the same | `b5b19706b5b142d9` |
| `watchos-sim-arm64` | the same | `0f4e69ff8fe2b697` |
| `wasm32-unknown` | IR, 183 files, and objects | `617529bf80ad1647` |
| `wasm32-wasi` | the same | `24d4952d64d05b40` |

Not shown: a linked Apple library (that wants a Mac) and the app's own screens; only the core was compared.

**The join changes neither 32-bit target.** Each comes out as its own branch's compiler makes it: the armv7 library (next part), and the IR of `arm64_32`, `f04e3b4a760bb6b9`, 190 files. So the runs of the Apple Watch session on 826127a61 stand for it, on the core they were made with.

#### armv7: the library a watch release ships

**A release builds with `BLOOD_CC` unset, so the NDK's clang compiles the C parts; that is another library than with `BLOOD_CC=clang-18`.** With the NDK's: `31de101a0ef3f4c8`, 14,492,754 bytes. With clang 18: `eafe3efa152fd4dd`, 14,614,038. All below is on the first, under `qemu-arm` with the static Bionic of the NDK r29. The emulator is not a watch, and that libc is not the watch's.

| Check | Result |
|---|---|
| The core against the Rust, seed 1 | 24 parts, 1,781,182 cases, 0 traps, 0 wrong |
| Seed 2 | 24 parts, 1,779,702 cases, 0 traps, 0 wrong |
| Threads, three modes | 40 rounds, 0 wrong |
| What is left in memory: `key`, `pairing`, `cosign` | nothing found |
| Constant time, two seeds | 162 + 208 + 806 and 161 + 208 + 818 cases, 0 wrong; `cosign_unlock`, 33 calls each: 0 differ |
| On Android 13's own 32-bit linker and libc, under `qemu-arm` (the Wear session, same library) | cases of `cosign`, `pairing`, `key`, `log`, two seeds: 504,564, 0 traps, 0 wrong; threads right; the talk with a phone and a second device on the Rust: 3,360 checks of 30 kinds, 0 wrong; memory search: nothing left behind |
| The recorded calls | not run: the player is for arm64 alone |

What differs between two secrets in the constant-time look is what was known from 31 December (above), and one more: 10 instructions of `Responder.respond`. They are the loop over the pinned phones, which are public keys; the accepted list allows 8 there and ARM's 64-bit index takes 2 more.

#### The compiler's own suite

**On 841dc95fe: all 1,296 test files under `compiler`, 19,545 tests, 0 refused, 6 counted as skipped. 17 failed in the batches:**

- **10 are of the table in `compiler.md`,** which fail on plain 0.0.27 by the same names: the umask test, `skill_drift`, `stat_cache`, `std_sysroot/startup`, two of `verdicts`, `host_tool`, two of `manage`, `expr_chain`. The table's other five pass here, where clang 23 is installed.
- **5 pass when run alone.** Four go past a limit of 180 or 300 s that is written in the test, beside three others on a busy machine; with a longer limit they pass on this compiler and on the pin's. The fifth, "K2 observe answers a spent VM step budget", met a clock of 500 ms first; alone it passes 3 of 3.
- **2 were new: tests that held what was true before the 32-bit targets** (`syscall`'s `long` is one word there, `arm64_32` probes its stack by 16 KiB). The emitted code is right; 0456e1ffa mends the tests and adds one for a program's runtime. The four test files it concerns: 117 tests, all passed.

**On 0456e1ffa, the head to be pinned: all 1,296 files, 19,546 tests, 0 refused, 6 counted as skipped, 10 failed: the same 10 of the table, `expr_chain` by the same stack overflow.** The four long tests (limit 900 s on the command line) and "K2 observe" pass in the batches this time.

**Speed of the compiler, pin against 0456e1ffa,** in turn on a machine doing nothing else, a cold cache each run, CPU seconds (user):

| Work | Runs each | Pin | 0456e1ffa | |
|---|---|---|---|---|
| The core's IR, one job (Blood's own part, without LLVM) | 10 | mean 24.69, least 22.36 | mean 24.78, least 22.06 | mean +0.4 %, least −1.3 % |
| The core, release library | 4 | mean 139.9 | mean 141.8 | +1.3 % |
| The compiler's own source (the pin's, for both), release | 2 | 1,739 and 1,668 | 1,618 and 1,966 | mean +5 % |
| Long test, derive with view fields | 2 | 843 and 966 | 1,016 and 1,133 | mean +19 % |
| Long test, view aggregates | 2 | 988 and 858 | 943 and 988 | mean +5 % |

The same work by the same compiler differs by up to 20 % between runs here, so the rows with two runs settle nothing under that. Where there are enough runs, on the core, no slowdown is seen. The first long test was slower in both of its runs here and in the single run before (83 against 63 s); why is not known. Each side compiles its own tree there, so it is not the same input. The outputs of the two compilers in rows 2 and 3 are the same bytes.

On the suite of 841dc95fe: 26 batches were first run with `BLOOD_STD_STORE` set, which makes tests fail that start a compiler of their own; what failed there was run again without it.

`blood lint` on the 50 files of the join, and on the mended one, says nothing new on a line that was changed.

clang 23 for these tests, 1:23.1.8~++20261215074230+8bd1f7f0e771 from apt.llvm.org, each checked against the archive's own list:

```
352aee753982760045d204853e9aa2b954c1ea34633a5bf4a9ef0dc7e2b4efae  clang-23.deb
b6b1dc9b3de01e6e60ec9248fe87b2db987d55e58987fdc598c9735ebe4afd65  libclang-common-23-dev.deb
7dc57d579a41b7fb43d50702317a6d0d8d2660cb7bf315ddc44670d04043448f  libclang-cpp23.deb
16b15f00cb4df92008675aa7b18bcd7c25f7447a78e9df4eb52c42b7a0d79c4a  libclang1-23.deb
db429d708795d37738dfce574217e2d63714bc57c99380fc8ef30a86dc0f6d8b  libllvm23.deb
752c76273411df0296f2bf4941bc75ec63a154ab4405c30ebb7c47215d327359  lld-23.deb
49d3563e796ed5148de366c3111f15ea334c0c9af5df6e9eb4280271af69e60e  llvm-23.deb
c857e5de2175dd9292ef4a6d3d5a85aa53691daf9d0a689dce50caa43255a2cb  llvm-23-linker-tools.deb
1afaf93b33ad3b44f423644ec9c51eb17b6eb32ed8a0e6bb555539ac7751c274  llvm-23-runtime.deb
ce29f1fd33981c1a9438a23a81f706e4a4d96136784bec258f8925fa2528613b  libclang-rt-23-dev.deb
```

#### To do it again

```
git clone https://github.com/vultisig/blood && cd blood && git checkout 0456e1ffad4a26fc4ce0a2c495b9b1c261ff3489
# the compiler: the recipe of compiler.md. The armv7 library as a release makes it: BLOOD_RELEASE_CC=libllvm, libLLVM 20.1, BLOOD_CC unset
# in this repository at 3f00e26d3:
sh mac/blood-ffi/build.sh --target android-armv7 --with mac/blood-ffi/for-tests/list_hold --with mac/blood-ffi/for-tests/shared_state
# the suite: BLOOD_STD_STORE and BLOOD_OFFLINE must be unset, or tests that start a compiler of their own fail
# in the blood checkout, the 1,296 files *_tests.blood under compiler:
blood test --timeout 900 FILES
```

### What is not in it

**`vulti/scrub-vl`:** where the processor has AVX512VL, registers 16 to 31 are wiped by the 128-bit form (which clears all 512 bits) in place of the 512-bit one. Its tests: scrub 8 of 8, scrub_e2e 1 of 1, trap_wipe 3 of 3; `cdylib_trap_abi` 4 of 13 here, as the pin does here, and whole with clang 23 at the fork session. The core on linux-x64: four parts, 252,662 cases, 0 wrong; the linux-arm64 library is the pin's, byte for byte. In a machine without the feature (Bochs) and with it hidden from the program it takes the old form and is right; no processor that faults on the short form was at hand. Speed: none seen here in small loops on two Xeons; the re-proof session's table on this commit 0.979 over 89 rows, about 5 % on small calls (a Xeon at 2.60 GHz, model not known), one row slower (dealing 3 shares, 1.07), to be measured again with the processor named.

### The rule (accepted by the coordinator)

1. `arm64_32` goes into the next pin as one commit **only if every other target's core is byte-identical with and without it**; else the watch gets a compiler of its own for the watch's library, pinned beside the first. So far it is identical (above).
2. `armeabi-v7a` as its own track on `vulti/targets-armv7`, by the same rule.

### Three sittings at a Mac, for the iOS queue

Each stands alone. `B` is a checkout of `vultisig/blood` at `vulti/targets-watch` 826127a618393ef7feab27199bdf5f9004081d37, `V` this repository.

**Sitting 1: what C says for `arm64_32` (15 minutes, no Blood needed).** Nothing runs; clang writes the facts into IR.

```sh
mkdir -p /tmp/a32 && cd /tmp/a32      # facts.c: the file below
xcrun --sdk watchos clang -target arm64_32-apple-watchos10.4 -S -emit-llvm -O1 facts.c -o facts.ll
xcrun --sdk watchos clang --version; xcrun --sdk watchos --show-sdk-version
grep -rn -B2 -A6 'os_sync_wait_on_address(' "$(xcrun --sdk watchos --show-sdk-path)/usr/include/os/os_sync_wait_on_address.h" | head -40
```

Send back: `facts.ll` whole, the two version lines, and the header lines (they say from which watchOS the wait exists: our floor of 10.4 rests on it). If `facts.c` does not compile, the error and which line: a header that is not on watchOS is an answer too.

```c
#include <stddef.h>
#include <stdint.h>
#include <time.h>
#include <setjmp.h>
#include <signal.h>
#include <pthread.h>
#include <dirent.h>
#include <dlfcn.h>
#include <unistd.h>
#include <sys/stat.h>
#include <sys/mman.h>
#include <sys/sysctl.h>
#include <sys/random.h>
#include <sys/resource.h>
#include <os/os_sync_wait_on_address.h>
#define SZ(n, t) int sz_##n = sizeof(t); int al_##n = _Alignof(t);
#define OFF(n, t, f) int off_##n = offsetof(t, f);
SZ(long, long) SZ(size_t, size_t) SZ(ptr, void *) SZ(time_t, time_t) SZ(off_t, off_t)
SZ(timespec, struct timespec) OFF(timespec_nsec, struct timespec, tv_nsec)
SZ(jmp_buf, jmp_buf) SZ(sigjmp_buf, sigjmp_buf)
SZ(pthread_t, pthread_t) SZ(pthread_key_t, pthread_key_t) SZ(pthread_attr_t, pthread_attr_t)
SZ(stat, struct stat) OFF(stat_mode, struct stat, st_mode) OFF(stat_size, struct stat, st_size) OFF(stat_mtim, struct stat, st_mtimespec) OFF(stat_ino, struct stat, st_ino)
SZ(dirent, struct dirent) OFF(dirent_reclen, struct dirent, d_reclen) OFF(dirent_type, struct dirent, d_type) OFF(dirent_name, struct dirent, d_name)
SZ(sigaction, struct sigaction) OFF(sigaction_mask, struct sigaction, sa_mask) OFF(sigaction_flags, struct sigaction, sa_flags)
SZ(stack_t, stack_t) OFF(stack_size, stack_t, ss_size) OFF(stack_flags, stack_t, ss_flags)
SZ(sigset_t, sigset_t) SZ(rlimit, struct rlimit)
void *rtld_default = RTLD_DEFAULT;
extern jmp_buf jb;
/* One call of each C function the watch's library uses: the IR shows how clang declares it. */
void *calls(void *p, size_t n, pthread_key_t k, uint64_t v, struct timespec *ts, int *sl) {
    void *m = mmap(p, n, PROT_READ, MAP_PRIVATE | MAP_ANON, -1, 0);
    munmap(m, n); mprotect(m, n, PROT_NONE); madvise(m, n, MADV_FREE);
    getentropy(p, n); clock_gettime(CLOCK_MONOTONIC, ts);
    pthread_key_create(&k, 0); pthread_setspecific(k, p);
    os_sync_wait_on_address(p, v, 4, OS_SYNC_WAIT_ON_ADDRESS_NONE);
    os_sync_wait_on_address_with_timeout(p, v, 4, OS_SYNC_WAIT_ON_ADDRESS_NONE, OS_CLOCK_MACH_ABSOLUTE_TIME, v);
    os_sync_wake_by_address_any(p, 4, OS_SYNC_WAKE_BY_ADDRESS_NONE);
    os_sync_wake_by_address_all(p, 4, OS_SYNC_WAKE_BY_ADDRESS_NONE);
    size_t len = sizeof(int); sysctlbyname("hw.ncpu", sl, &len, 0, 0);
    pthread_attr_t a; pthread_attr_init(&a); pthread_attr_setstacksize(&a, n);
    if (_setjmp(jb)) return (void *)dlerror();
    return (char *)dlsym(RTLD_DEFAULT, "x") + sysconf(_SC_PAGESIZE) + (size_t)pthread_self();
}
```

This file was written on Linux and **never compiled against Apple's headers.**

**Sitting 2: the library linked (about 40 minutes, most of it building).**

```sh
git -C B fetch origin vulti/targets-watch && git -C B checkout 826127a618393ef7feab27199bdf5f9004081d37
unset BLOOD_STD_STORE BLOOD_DB BLOOD_LTO BLOOD_CC BLOOD_CPU; export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
(cd B && BLOOD_CACHE_DIR=/tmp/a32/cache-seed <upstream's blood 0.0.27> build --dev blood.drive.main -o /tmp/a32/bin/blood)
(cd B && BLOOD_CACHE_DIR=/tmp/a32/cache /tmp/a32/bin/blood build --std-store /tmp/a32/std-store)
export PATH=/tmp/a32/bin:$PATH BLOOD_STD_STORE=/tmp/a32/std-store BLOOD_CACHE_DIR=/tmp/a32/cache VB_BLOOD=0.0.27
cd V && sh mac/blood-ffi/build.sh --target watchos-arm64_32 -o /tmp/a32/lib 2>&1 | tail -5
lipo -info /tmp/a32/lib/libvulti_blood.a; ls -l /tmp/a32/lib/libvulti_blood.a
mkdir /tmp/a32/x && cd /tmp/a32/x && ar x ../lib/libvulti_blood.a && otool -hv "$(ls | head -1)" | tail -2
nm -u ../lib/libvulti_blood.a | sort -u > ../undefined.txt; wc -l ../undefined.txt
printf 'int main(void){return 0;}\n' > m.c
xcrun --sdk watchos clang -target arm64_32-apple-watchos10.4 m.c -Wl,-force_load,../lib/libvulti_blood.a -o ../linked 2>&1 | tail -20
```

Send back: the `build.sh` lines, `lipo` (it must say `arm64_32`), `otool` (`ARM64_32`), `undefined.txt`, and what the link says. If a step stops, its last 30 lines. This is a `--dev` compiler for a first look, not the pinned recipe: nothing built with it is for release.

**Sitting 3: on the owner's watch.** Only after 1 and 2 are read here and what they show is mended. The watch session's own procedure (`reports/production/watch-apple.md` on `vulti-wip/watch-26.9`) with the library of sitting 2 in the watch app's `arm64_32` slice: its recorded calls against the Rust's answers, a deliberate trap through an entry (the app must go on, the error must come back), and the watch session's stack and memory searches. Send back: the counts, and for anything wrong the entry's name and the first differing bytes.
