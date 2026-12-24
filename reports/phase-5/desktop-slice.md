# Phase 5, second slice: the shared Kotlin engine over Blood logic

Date: 2026-12-24. Blood 0.0.22, JDK 17, Kotlin 2.4.21, macOS 26.6 on arm64. The
app is the local branch `blood-desktop-slice` of Vulti, from 0b6c407 (then the
tip of `harden-apps`), not pushed. The Blood is the committed modules of
`6881caa`. **Nothing was launched**, on a desktop, a device or an emulator.

## Answer

The desktop and Android apps build with a switch, `-Pvulti.blood=on`, off by default.

- **Off**: every class of the base commit is there with the same instructions.
  (27 of 1,679 files differ in bytes: line numbers, a `nop` where an `if` was,
  Compose's source positions.) The desktop jar also carries the unused wrappers
  (0.22 MB); on Android R8 removes them.
- **On**: the calls below run in Blood on macOS arm64. Libraries for Linux x64,
  Linux arm64 and Android arm64 are built and have **never been run**.
  Everywhere else the code from before answers.

## Targets

| Target | Blood lists it | Shared library here | Run here |
|---|---|---|---|
| macOS arm64 | yes | built, 1,079,905 bytes, macOS 14.0 | **yes** |
| macOS x64 | yes | **no**: `unsupported relocation with subtraction expression, symbol '_.fn_…' can not be undefined in a subtraction expression`, then `cannot compile inline asm`; `--emit staticlib` is refused | no |
| Linux x64 | yes | Blood's own link fails (no `crti.o`, `-lc`: no sysroot). Its archive, linked by zig 0.17.1: 1,267,752 bytes, glibc 2.25 | no |
| Linux arm64 | yes | the same: 1,040,680 bytes | no |
| Windows x64 | yes | Blood's link fails: no `kernel32.lib`, `synchronization.lib`, `bcrypt.lib`, `ws2_32.lib`, `msvcrt.lib`, `ucrt.lib`, `vcruntime.lib`, `legacy_stdio_definitions.lib`. Linked by zig with a stand-in `_fltused`: a DLL with 38 exports. **Experimental, not installed by default** | no |
| Windows arm64 | yes | the same libraries are missing; not taken further. Vulti ships none | no |
| Android arm64-v8a | yes | built with the NDK, 1,014,672 bytes, 16 KB pages | no |
| Android x86_64, armeabi-v7a | **no**: `unrecognized target` | | |

`scripts/build-desktop.sh` and `scripts/build-android.sh` build one library
from the committed sources of six modules (38 functions, one runtime) and check
its exports. The Linux archives need the NDK's `llvm-ar` and zig on the build machine.

## How Kotlin calls it: JNA

JNA 5.17.0 already ships on desktop, Android and Wear, for UniFFI. Java 17 has
no Panama. JNI is quicker, but needs a shim built and shipped for each target.

Median of 9 runs of 100,000 calls, on Java 17; the range is over five processes:

| | ns a call | Heap |
|---|---|---|
| a JNA call that does nothing | 57 to 72 | 0 B |
| the smallest call with its wrapper (`passwordBits`) | 360 to 451 | 16 B |
| a UniFFI call that does nothing (`maxBlobSize`) | 69 to 133 | 24 B |

An earlier run (median of 101, another JDK): no-work call 100 ns by JNA, 27 by JNI.

A missing library, a trap or a malformed answer is caught in one place
(`engine/Blood.kt`), logged as the function's name and a number, and answered
by the old code. A test runs every call in a process with no library: right
answers, one line of log.

## What is wired

| Call | Where | Blood |
|---|---|---|
| the list: rows, search, filter, sort, letter sections, label and username groups | `visibleEntries`, `groupsFor`, `sections` | `list_model.view` |
| Recent; a site's logins | `recentOf`; `siteLogins` | `view`; `site` |
| password import | `PasswordImport.plan`, `notIn` | `password_import` |
| password health, breach prefixes | `Health` | `health` |
| login pages stored and shown | eight places | `login_page.normalize` |
| codes on screen | the code row, desktop and Android | `totp.code_at` |
| the generator's strength line | the form, desktop and Android | `genpass.strength_line` |
| devices not seen | Android only: the desktop has no such card | `behind` |

Not wired: codes for autofill, the browser and agents; the generator; the
list's menu choices; the file explorer. **The watch app calls none of these**,
so it has no switch and no library.

## Proof

`BloodTest`: the same inputs through both paths, once with the app's own core
and once with a scratch copy that has `harden-login_page`, `-health`, `-totp`,
`-item` and `-genpass` merged (Blood is a port of those; they are not in this branch).

| Call | Cases | Apart, hardened core | Apart, the app's core |
|---|---|---|---|
| import plan, without login pages | 20,007 | 0 | 0 |
| the login pages in it | 20,007 | 0 | 16 |
| import `notIn` | 15,767 | 0 | 0 |
| the 710 golden imports, plan and `notIn` | 710 and 628 | 0 | 0 |
| list rows; Recent; site pages | 12,000 each | 0 | 0 |
| label and username groups | 2,662 | 0 | 0 |
| letter sections, ordinary text | 1,404 | 0 | 0 |
| letter sections, awkward text | 1,374 | 426 | 429 |
| letter sections, compatibility letters | 1,365 | 939 | 941 |
| `normalizeLoginUrl` | 21,954 | 0 | 40 |
| `totpCode` | 20,055 | 0 | 3 (which error, for a code that is with its owner) |
| password health | 1,501 | 0 | 1,330 |
| the same without "weak" and the order | 1,501 | 0 | 0 |
| breach prefixes; strength; devices not seen | 1,501; 1,024; 20,046 | 0 | 0 |

The letter sections have two causes and no other; with Blood's letter for a
title put into the old code, all 4,143 are equal:

- **Expected** (DIFFERENCES.md, class 6): "ª", "Ⓐ", "𝐀", "ℕ", "Ǆ" go under "#".
- **Finding, not in DIFFERENCES.md**: a title that starts with an invisible
  space (U+200B). Kotlin's `letterOf` keeps it, so "#"; Blood drops it, so "B"
  for "bob". Apple's `.whitespaces` holds U+200B too, so Blood is with the Mac.

The same cause makes a second finding: for a search of nothing but U+200B, Blood says
the long list applies and Kotlin's `isLongList` says not (19 of 12,000). The app
asks `isLongList`, so nothing shows. Folders alike but for case do not come up:
the file explorer is not wired.

Also tested: 64 threads; input buffers wiped; no wrapper prints what it holds.
A library of `05bdc00` (with the JSON reader that came during this work) passes
`BloodTest` with both cores too.

### Suites

| | Tests | Failed | Skipped |
|---|---|---|---|
| desktop, base commit | 400 | 0 | 0 |
| desktop, off | 416 | 0 | 1 |
| desktop, on, first run | 416 | **1** | 15 |
| desktop, on, second run | 416 | 0 | 15 |
| Android unit tests, off | 39 | 0 | 0 |
| `android/engine-test`, off | 1,476 checks | 0 | |

- The 15 skipped with it on are `BloodTest`, which needs the old code to compare with.
- The failure was `DesktopLoopbackTest.sharingWithAnotherAccount`, at a check of
  a file's owner that calls no Blood. Another network test of mine ran at the
  same time. It passed alone (twice on, once off) and in the second full run.
  I take it for timing; I did not find the cause.
- The timing test came after these runs and is skipped unless asked for.
- The Android tests make no Blood call: the library cannot load in them. Both
  Android builds were made on and off, with R8, and the library and its bound names are in the
  phone app only when on.

## Measurements

**Size.** The packaged app could not be built offline: Gradle's cache lacks
`org.jetbrains.compose:gradle-plugin-internal-jdk-version-probe:1.12.2`. Instead:

| | Off | On |
|---|---|---|
| desktop jar, with this Mac's core | 8,585,319 | 10,223,028 (three Blood libraries, 1.64 MB packed) |
| `vulti-agent` folder | 40,428 KB | 44,684 KB |
| Android phone app (profile build) | 91,435,386 | 92,500,423 |

**Time and heap**, a made-up vault of 5,000, release core. Each number is the
median of five processes; "warm" is the middle of nine after 20 rounds. Load
was 19 to 31, so read these as rough. Heap leaves out direct buffers.

| Call | First, Blood | First, old | Warm, Blood | Warm, old | Heap, Blood | Heap, old |
|---|---|---|---|---|---|---|
| list, Name | 51 ms | 52 ms | 7.2 ms | 7.1 ms | 1.4 MB | 6.6 MB |
| **list, search "bank"** | 7.9 ms | 6.3 ms | **6.8 ms** | **3.1 ms** | 1.6 MB | 2.1 MB |
| **list, Recently changed** | 5.6 ms | 9.1 ms | **5.4 ms** | **2.8 ms** | 1.2 MB | 0.9 MB |
| list, Label | 7.6 ms | 10.1 ms | 6.6 ms | 6.4 ms | 1.4 MB | 4.4 MB |
| **list, Username** | 20.6 ms | 13.2 ms | **8.7 ms** | **6.1 ms** | 2.9 MB | 3.3 MB |
| **site page** | 5.6 ms | 1.5 ms | **4.4 ms** | **0.9 ms** | 1.0 MB | 144 B |
| import of 3,000 | 52 ms | 76 ms | 19 ms | 43 ms | 17.9 MB | 42.7 MB |
| **import, `notIn`** | 4.8 ms | 1.8 ms | **4.2 ms** | **1.5 ms** | 0.4 MB | 0.9 MB |
| password health | 65 ms | 148 ms | 45 ms | 127 ms | 4.4 MB | 10.0 MB |
| breach prefixes | 7.7 ms | 6.4 ms | 5.6 ms | 6.2 ms | 3.6 MB | 9.7 MB |
| devices not seen | 1.6 ms | 0.4 ms | 1.1 µs | 6.2 µs | 992 B | 4,120 B |
| login page | 21 µs | 35 µs | 1.3 µs | 8.2 µs | 440 B | 3,632 B |
| one-time code | 1.7 ms | 0.2 ms | 1.8 µs | 6.3 µs | 720 B | 2,892 B |
| strength line | 0.9 ms | 0.3 ms | 0.5 µs | 31 µs | 368 B | 2,350 B |

**On the JVM the list gains nothing in time**, unlike on the Mac: warm Kotlin
is as fast or faster, and the vault is framed for each call. Import, health and
the small calls gain. Loading the library takes 7 to 18 ms, once.

**Lines.** Adapter 264 (210 of code) and the switch 11; 61 changed at the call
sites and builds; generated Kotlin 2,248. Kotlin that is only a fallback when on:
about 105 in `ListModel.kt` and 190 in `PasswordImport.kt`, counted by hand. None
can go while any shipped target lacks Blood.

## What Blood blocks

- No library for macOS x64, Android x86_64 or 32-bit Android; Windows only by a
  link of our own. So the Kotlin and the Rust stay.
- No Linux or Windows sysroot of its own: those links are ours to look after.
- No compatibility decomposition (the letters under "#").

## For a person to check

Merge the `harden-*` branches first, or Password health and stored login pages change.

1. **The Mac, in a separate macOS account** (it would use the real account's
   data folder otherwise):

   ```sh
   cd <vulti checkout on blood-desktop-slice>
   scripts/build-desktop.sh --host-only
   <vulti-blood>/scripts/build-desktop.sh --into "$PWD" macos-arm64
   cd desktop && VULTI_DEV=1 ./gradlew run -Pvulti.blood=on 2>&1 | grep '\[vulti\] blood'
   ```

   Look at the list, search, sorts, a site page, a CSV import of made-up logins,
   Password health and a code. A line of output means a call fell back.
2. **Linux x64 and arm64**, which run none of this yet: `BloodOnTest` there, with
   `./gradlew test --tests '*BloodOnTest' -Pvulti.blood=on`. It must pass, not be skipped.
3. **Android arm64**: `<vulti-blood>/scripts/build-android.sh --into <vulti
   checkout>`, then in `android/` `./gradlew :vault:installProfile
   -Pvulti.blood=on`, and `adb logcat | grep 'vulti. blood'`. To compare both
   paths there, `BloodTest` must become an instrumented test (`androidTest`, which the project
   does not have) on an arm64 phone or an arm64 emulator.
4. Whether macOS 14 runs the library.
