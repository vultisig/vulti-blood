# Blood iOS: the watch app on the Blood core, second pass (the small wrapper run, the hill climb, A2 again, A4, A3)

DRAFT. 2026-12-27, the Mac of `setup.md`: macOS 26.6, Xcode 27.2 (27B52), Swift 6.4.2, watchOS 27.2 simulator, Blood 0.0.23 (#a6b7e1c4).
An experiment: nothing ships, no cryptographer has read the ports. No cryptography, format, derivation, nonce, key handling or
random generation was changed, in Blood or in Swift. Nothing was committed or pushed. Ad-hoc signatures only.
**The Mac was busy throughout** (load average 5 to 53, other agents' builds and simulators), everything of mine at `nice 15`:
times are not clean. Where it matters I give the least of several runs taken by turns, not only the median.

## Answer

- **The small wrapper is real and runs.** `watch/internal-wrapper-local.py` takes `public` off the copy of the wrapper in the checkout
  (1,375 declarations; `binding.py` and `DropIn/` untouched). The watch program: **3,124,384 bytes as built, 2,147,280 stripped,
  the app 4,562,115**; 27 of 331 functions left, none missing that the watch calls. It starts in the simulator, `smoke: ok`, speed table made.
- **After the hill climb: 2,062,384 bytes stripped and signed, the app 3,500,115.** The Rust program is 8,640,544 stripped (`baseline-1.md`): **Blood's is 24% of it.**
  With the word lists cut to what the watch can show (a trial, not applied) the app would be 2,317,047.
- **A2 three times: the three "new" rows stay over 1.00**: `KeyShare.fromBytes` 1.43 to 1.59, `seal` of 300 bytes 1.18 to 1.26, `open` 1.12 to 1.25.
  All three are in the core, not the wrapper (measured: the C function alone). Two wrapper changes take `seal`/`open` to 1.08 and the constants from 7.00 to 2.00 (0.02 against 0.01 microseconds).
- **A4: the four screens are the same on both cores but for the clock** (every differing pixel is in the box x 299..383, y 39..63).
- **A3: a harness of my own on the Blood core: `--cosigner` 3 of 3 runs pass (90 `ok` each). `--watch` passes 15 of 18 runs (63 `ok`); 3 stop at one
  timing check, which the same harness on the RUST core also fails (2 of 10) on this busy Mac.**
- A5: the iPhone app (Rust core) with the Blood watch app in it builds, a pair of our own simulators is made and both apps are installed. **Not launched:** the iPhone app starts tailcat at launch, which reaches a public relay.

## 1. The wrapper without `public`

By the coordinating session's word this is the watch's own step, not a change of `binding.py`:

- **`watch/internal-wrapper-local.py <vulti_ffi.swift> [-o file]`** (new; plain Python 3, nothing of a Mac). Removes the access word at the start of a
  declaration and nothing else; adds one comment line. It stops and writes nothing when the file is not `binding.py`'s, when a `public` stands before a
  word it does not know, when there is `open`, `@inlinable`, `@usableFromInline`, `@frozen` or `package`, when fewer than 1,000 declarations had the word,
  when an access word is left, or when more than those words changed. `--self-test`: 6 of 6 broken inputs caught. A second run says "nothing to do".
- **`watch-2/drop-in-local.patch`**: `watch/drop-in-local.sh` runs it after the copy (`WATCH_PUBLIC=1` leaves the wrapper as it was). The patch applies; `sh -n` passes.
  **I did not run the patched `drop-in-local.sh` whole**: I ran the script on the checkout's copy by hand, which is the line the patch adds.
- The cloud's `watch/drop-in.sh` needs the same one line after its `cp`; I wrote no patch for that file.

```sh
cp mac/swift/DropIn/vulti_ffi.swift ../vulti-watch/bindings/blood/ && python3 watch/internal-wrapper-local.py ../vulti-watch/bindings/blood/vulti_ffi.swift
(cd ../vulti-watch/apple && nice -n 15 xcodebuild -project Vulti.xcodeproj -target VultiWatch -configuration Release -sdk watchsimulator \
   SYMROOT=<scratch>/build-step1/sym OBJROOT=<scratch>/build-step1/obj ARCHS=arm64 VULTI_RUST=YES CODE_SIGN_IDENTITY=- LD_GENERATE_MAP_FILE=YES build)
```

`** BUILD SUCCEEDED **`, 0 errors (11 s). arm64, `platform 9`, `minos 10.4`, ad hoc, `org.vulti.blood.watch`, no team. `uniffi_vulti`, `rust_`, `picture.gallery`: 0 symbols.

| | Step 0, with `public` (`watch-1.md`) | Without |
|---|--:|--:|
| Program as built | 9,921,760 | **3,124,384** |
| after `strip -x` | 7,384,704 | **2,147,280** |
| `VultiWatch.app`, 28 files | 11,359,491 | **4,562,115** |
| Blood core in the map | 4,675,914 | 1,302,309 (`__text` 916,448) |
| Wrapper | 1,612,890 | 249,071 |
| The app's Swift | 355,339 | 352,860 |
| Linker's own | 70,630 | 24,054 |
| `vb_mac_*` functions | 331 | **27** |

**The 27 against `watch/calls.py`'s 28:** the one not there is `vb_mac_own_identity`, which `calls.py` itself lists as "compiled in, called by nothing on the watch".
Nothing the watch calls is missing. (`nm` also shows 174 `.cold.N` pieces of those 27; they are parts of them.)

**Run** in "BloodIOS-watch" (25B38530-...), headless: `simctl install` 0, `simctl launch` 0, the process stays in `launchctl list`; the picture
(`watch-2/watch-blood-internal.png`) is the same screen as before: the key, "Add on your iPhone", "26.6 (6)".
`watch/smoke-wrapper-local.sh` (new: `smoke.sh` with the wrapper's path given and `-dead_strip`): program 1,556,592 bytes, 6 functions;
`newPqIdentitySeed: 32 bytes, two differ: true`, `cosignerFirstId 6, cosignerLastId 15`, **`smoke: ok`**.
`watch/speed.sh` (the cloud's, unchanged, through a mirror) with this wrapper in the checkout: no `FAILED`; its Blood program is 2,303,984 bytes (8,887,904 with `public`); table: `watch-2/speed/speed-internal.txt`.

**Is the same safe for the Mac app? By reading, yes; I built no Mac app.** `apple/project.yml` gives `../bindings/swift/vulti_ffi.swift` as a source file
to each of the eight targets that use it; no Swift file of the app imports a module that holds it, and no target is a framework or a library.
So nothing outside a module sees the wrapper's names. The app's own `public protocol Redacted` (`Shared/Core/Connection.swift`) with the wrapper's types conforming compiles
(the watch target has it). `mac/swift/Package.swift`'s tests use `Sources/VultiBlood`, not the drop-in, and are not touched by the script.
What reading cannot say: whether the Mac target's link then drops something it reaches only by name at run time. I saw no such use (`NSClassFromString`, `dlsym` of a wrapper name) in the wrapper.

## 2. The hill climb

One change a step. Sizes: the Release watch app for the simulator, arm64. Speed: `watch/Speed.swift` in "BloodIOS-watch"; "B/A least" is the least of 5 runs by turns
of two programs that differ in the one change (`watch/ab-local.sh`), since medians moved by 30% with the load. The whole ledger: `watch-2/ledger.csv`.

| Step | The one change | Built | Stripped | App | Speed | |
|---|---|--:|--:|--:|---|---|
| bar | Rust core (`baseline-1.md`) | 11,255,488 | 8,640,544 | 12,693,207 | 1.00 | |
| 0 | Blood, the cloud's scripts, `public` | 9,921,760 | 7,384,704 | 11,359,491 | 6 rows over 1.00 | start |
| 1 | wrapper without `public` | 3,124,384 | 2,147,280 | 4,562,115 | as step 0 | **KEPT** |
| 2 | linker: `-dead_strip_dylibs`, `-deduplicate`, `-fixup_chains`, `-merge_zero_fill_sections` | same | same | | not run | REVERTED: 0 bytes each (`-dead_strip` is on already; `-x`, `-S` only do what `strip` does) |
| 2b | linker: `-no_function_starts -no_data_in_code_info` | | 7,520 less | | not run | REVERTED: tools that read a crash need the table |
| 3 | wrapper: one object held without arrays | 3,107,936 | 2,129,936 | 4,545,667 | `seal` 300: 0.84, `open` 300: 0.89, `toBytes` 0.87 of step 1; others 0.95 to 1.07 | **KEPT** |
| 4 | wrapper: the two constants asked once | 3,108,480 | 2,129,936 | 4,546,211 | constants 0.06 to 0.01 µs | **KEPT** |
| 5 | wrapper: `OSAllocatedUnfairLock` for `NSLock` | | | | 0.97 to 1.03 | REVERTED: nothing outside the noise |
| 6 | Swift `-Osize` (app's Swift and wrapper) | 3,232,832 | 2,066,720 | 4,670,563 | 0.88 to 1.10, no direction | **KEPT**, see below |
| 7 | `strip` (all) for `strip -x`, signed | | **2,062,384** | **3,500,115** | not run | **KEPT**: 2,048 bytes; the app starts |
| 8 | TRIAL: word lists cut to the watch's own text | | | 2,317,047 | not run | **NOT APPLIED**: the owner's word first |
| 9 | the crash table off by a switch | | | | | NOT TRIED: there is no switch |

Each KEPT state: `smoke: ok` and the app starts (pictures `watch-blood-internal.png`, `watch-blood-kept.png`, `watch-blood-kept-stripped.png`: the same screen).
**I stopped for time, not because three candidates in a row gave nothing.** Not tried: LTO; a wrapper without the types the watch never names; anything in the core.

**Step 3, `watch-2/wrapper-held-one.patch`** (`mac/swift/App/Core.swift`, `binding.py`; applied in scratch only). `BloodObject.held([object]) { n in ... n[0] }` made three arrays and a sort
for each call on one object. A second `held` for one object locks, reads the number and calls; the generator writes it where a call has one object (106 of 129 places), and 13 places by hand in `Core.swift`.
The lock, the "no longer holds this" error and the loss after a trap are as before. Calls with two objects keep the old form.

**Step 4, `watch-2/wrapper-constants.patch`** (`Core.swift`). `cosignerFirstId()` and `cosignerLastId()` asked the library each time (0.03 µs each, 0.018 of it in the C function);
now a `static let` each, asked once. They are constants of the library.

The two patches apply in that order to the tree as it is, and `binding.py` then writes, after `internal-wrapper-local.py`, the wrapper I measured (sha256 `c3c9a905253fa8d3`).
Without the patches `binding.py`'s output is byte for byte `DropIn/vulti_ffi.swift`.

**Step 6, `-Osize`**, is a build setting (`SWIFT_OPTIMIZATION_LEVEL=-Osize` on the command line; the released project has `-O`). 63,216 bytes less stripped (the wrapper 241,362 to 213,647, the app's Swift 351,435 to 309,699);
as built the file is bigger, from more symbols. On the 16 timed calls I see no cost: least-of-5 ratios scatter from 0.88 to 1.10 with `seal` 300 at 0.88 and `open` 300 at 1.10. **What a person sees, the screens' own drawing, was not timed.**
By the owner's rule (speed before bytes) this one should be confirmed on a quiet machine or dropped; it is 3% of the program.

**Step 8, the word lists.** The app copies `i18n/words/*.json` whole into every target: **1,277,839 bytes, more than half of the watch app after step 7.**
`watch/words-local.py` (new, a trial) keeps, for each language, the entries whose key is a string literal in one of the watch's 14 Swift files (every literal, not only those in `tr(...)`) or a key of `core.json`:
179 of 1,665 entries, **94,771 bytes**. With them in a copy of the app, the first screen in German and in Japanese is pixel for pixel the one with the whole lists (`watch/same-picture-local.py`: `same`; German and Japanese differ from each other, so the check can fail).
Not applied: it changes what the app ships, and I looked at one screen of it.

### What is left, and why (after step 7)

| Part (map of step 6) | Bytes |
|---|--:|
| Blood core | 1,302,201 |
| The app's Swift | 309,699 |
| Wrapper | 213,647 |
| Linker's own | 24,998 |

In the core (`-why_live`, `watch-2/why-live-internal.txt`):

- **The public suffix list, one string of 150,771 bytes, and the site rules and list index around it (about 40 KB more) are live through `vb_mac_object_end`.** That one function ends every kind of object;
  the branch for an unlocked vault (`objects.secret_ended` → `session.Unlocked.release` → `list.Lists.release` → `list.Index.of` → `list.read_hosts` → `sites.shown` → `sites.rules`) is linked though the watch never holds a vault.
  **About 190 KB, a tenth of the program, for the library's session:** only a change in the core (how `object_end` reaches the kinds) can drop it.
- `std.rt` 245,656 bytes: the runtime with its thread pool, profiler and sanitizer start-up (`prof_emit_table`, `pool_rescue_loop`, `WidthController.step` are live through the trap path of any export). The compiler's.
- Crypto the watch does use: ML-DSA 41,404, ML-KEM 38,000, P-384 35,676, P-256 25,676, `std.crypto` 87,956. One 65,536-byte constant table (`_qconst_val_d79b...`); I did not find whose.
- **The crash table: `__TEXT,__blood_blame` 39,355 bytes** (203,254 before step 1), and its writer about 5 KB. `blood build --help` has no switch for it. The owner decided the apps send no crash reports: **for the compiler's session.**
- In the wrapper, about 106 KB is `VBMac`'s types: value witnesses and `Equatable`/`Hashable` of all 81 shared types (`Entry`, `FoundLogin`...), which Swift keeps for any type that is declared. A wrapper written for the watch's 30 types would drop most of it; that is a generator's work, not tried.

## 3. A2 again: `watch/speed.sh` three times (the cloud's, unchanged drop-in with `public`)

Each number is one run's "median of three runs' medians"; `nice 15`, load average 17 to 33. Whole output: `watch-2/speed/speed-public-{1,2,3}.txt`. No run said `FAILED`.

| Call | Rust µs, runs 1 2 3 | Blood µs, runs 1 2 3 | Blood / Rust, runs 1 2 3 | least | median |
|---|---|---|---|--:|--:|
| cosignerFirstId and cosignerLastId | 0.01 0.01 0.02 | 0.07 0.07 0.06 | 7.00 7.00 3.00 | 3.00 | 7.00 |
| splitQr, with a vault's name | 0.98 1.02 1.02 | 0.21 0.22 0.23 | 0.21 0.22 0.23 | 0.21 | 0.22 |
| readOffer | 22.53 23.98 24.23 | 12.19 13.36 13.00 | 0.54 0.56 0.54 | 0.54 | 0.54 |
| SessionResponder.init, pinned, and response | 993.10 1041.31 1065.56 | 441.55 479.69 460.32 | 0.44 0.46 0.43 | 0.43 | 0.44 |
| a whole session, both ends | 2343.76 2655.36 2473.07 | 1290.96 1466.62 1357.33 | 0.55 0.55 0.55 | 0.55 | 0.55 |
| openEnrollPart | 101.16 105.50 94.99 | 83.62 90.86 89.49 | 0.83 0.86 0.94 | 0.83 | 0.86 |
| enrollCosigner | 1019.30 1072.86 1095.98 | 364.26 399.30 394.35 | 0.36 0.37 0.36 | 0.36 | 0.36 |
| **KeyShare.fromBytes** | 4.09 4.33 4.26 | 5.84 6.87 6.38 | 1.43 1.59 1.50 | **1.43** | **1.50** |
| KeyShare.toBytes | 4.28 4.52 4.58 | 2.16 2.52 2.37 | 0.50 0.56 0.52 | 0.50 | 0.52 |
| KeyShare.deviceId, epoch, vaultPublicKey | 0.49 0.52 0.51 | 10.18 11.16 11.02 | 20.78 21.46 21.61 | 20.78 | 21.46 |
| cosignUnlock | 964.89 1025.99 1035.64 | 298.36 336.57 318.99 | 0.31 0.33 0.31 | 0.31 | 0.31 |
| **SecureSession.seal, 300 bytes** | 1.49 1.52 1.59 | 1.78 1.91 1.88 | 1.19 1.26 1.18 | **1.18** | **1.19** |
| **SecureSession.open, 300 bytes, with the phone's seal** | 3.05 3.12 3.16 | 3.41 3.90 3.70 | 1.12 1.25 1.17 | **1.12** | **1.17** |
| SecureSession.seal, 60000 bytes | 179.67 190.09 190.33 | 36.92 44.67 40.69 | 0.21 0.23 0.21 | 0.21 | 0.21 |
| SecureSession.open, 60000 bytes, with the phone's seal | 361.30 395.27 381.95 | 75.41 90.49 80.54 | 0.21 0.23 0.21 | 0.21 | 0.21 |
| newPqIdentitySeed | 0.56 0.58 0.60 | 2.14 2.55 2.29 | 3.82 4.40 3.82 | 3.82 | 3.82 |

**The three rows new on the Mac are confirmed: over 1.00 in each of the three runs.** Ten rows are under 1.00 in each run.

### Why: the wrapper or the core? (`watch/Split.swift`, `watch/split.sh`, new)

The same call three ways on the Blood core: by the app's name, by the wrapper's typed call without the object, and the C function alone with a buffer of its own. Least of 21, microseconds (`watch-2/speed/split-1.txt`):

| | The app's name | Typed call | **C alone** | Rust, the app's name |
|---|--:|--:|--:|--:|
| the two constants | 0.069 | 0.068 | 0.042 | 0.01 |
| `KeyShare.fromBytes` with the object's end | 6.204 | 5.889 | **5.999** | 4.1 to 4.3 |
| `vaultPublicKey` | (three calls 12.6) | 11.266 | **11.096** | (three calls 0.5) |
| `deviceId` | | | **0.192** | |
| `seal`, 300 bytes | 2.124 | 2.096 | **1.813** | 1.5 to 1.6 |
| `newPqIdentitySeed` | 2.302 | | **2.502** | 0.6 |

(An earlier run of the same program, quieter: `seal` 1.775 / 1.518 / 1.576.) **In every slow row the C function alone already takes more than the Rust takes through its whole Swift.**

- **`KeyShare.fromBytes`: the core.** Nothing to win in the wrapper (6.2 against 6.0). Read: `key.blood`'s export does `defer unlock.cover_stack()`, reads the share's JSON and holds the object; the object's end wipes it. I did not time those parts apart. **For the library's session.**
- **`seal`/`open` of 300 bytes: the core, plus 0.2 to 0.3 µs of wrapper**, which step 3 removes: 1.19 → **1.08** (seal), 1.17 → **1.08** (open). The rest is the C function (`linux.md` names the stack's wipe, about 2 µs there; I did not time it apart).
- **The constants:** half wrapper, half the export itself (0.021 µs a call for a function that returns a byte). Step 4: 7.00 → 2.00, which is 0.02 against 0.01 at the table's two decimals.
- **A plain reading of a held object costs 0.19 µs in C alone** (`key_share_device_id`); the Rust's three readings take 0.5 together through Swift. This is what will be left of the worst row after long-point. For the library's session.
- `newPqIdentitySeed`: the core (`linux.md`: the wipe of 96 KiB of stack). Once in a watch's life.

### The table with what was kept (steps 1, 3, 4; `-O`), and with long-point

`watch/speed-local.sh` (new: `speed.sh` with the output folder, the wrapper and the library given). One run each (three by turns inside). `watch-2/speed/sp-final.txt`, `sp-final-lp.txt`.

| Call | Rust µs | Blood µs, kept | Blood / Rust | **with long-point, NOT ON MAIN YET**: Blood µs | Blood / Rust |
|---|--:|--:|--:|--:|--:|
| cosignerFirstId and cosignerLastId | 0.01 | 0.02 | 2.00 | 0.02 | 2.00 |
| splitQr, with a vault's name | 1.05 | 0.22 | 0.21 | 0.22 | 0.22 |
| readOffer | 24.64 | 12.98 | 0.53 | 13.04 | 0.54 |
| SessionResponder.init, pinned, and response | 1053.72 | 455.87 | 0.43 | 465.08 | 0.41 |
| a whole session, both ends | 2481.95 | 1339.46 | 0.54 | 1390.74 | 0.56 |
| openEnrollPart | 93.39 | 86.82 | 0.93 | 95.90 | 0.96 |
| enrollCosigner | 1059.34 | 395.82 | 0.37 | 397.85 | 0.37 |
| KeyShare.fromBytes | 4.19 | 6.77 | 1.62 | 6.63 | 1.58 |
| KeyShare.toBytes | 4.41 | 1.84 | 0.42 | 2.40 | 0.54 |
| KeyShare.deviceId, epoch, vaultPublicKey | 0.51 | 10.30 | 20.20 | **1.15** | **2.25** |
| cosignUnlock | 1023.25 | 313.92 | 0.31 | 326.85 | 0.32 |
| SecureSession.seal, 300 bytes | 1.55 | 1.68 | 1.08 | 1.71 | 1.12 |
| SecureSession.open, 300 bytes, with the phone's seal | 3.12 | 3.37 | 1.08 | 3.51 | 1.13 |
| SecureSession.seal, 60000 bytes | 194.06 | 41.85 | 0.22 | 42.32 | 0.22 |
| SecureSession.open, 60000 bytes, with the phone's seal | 394.10 | 84.82 | 0.22 | 83.07 | 0.21 |
| newPqIdentitySeed | 0.59 | 1.95 | 3.31 | 2.13 | 3.61 |

**Long-point** is `origin`'s `vulti-wip/long-point` at 534f5ba0, fetched into a scratch clone (it borrows this repository's objects, read only), its `mac/blood-ffi/build.sh --target watchos-sim-arm64`
unchanged: "built 331 functions, 10483192 bytes, sha256 fac569774b3eba78"; header and drop-in the same as main's. **The worst row goes from 10.30 to 1.15 µs** (by turns, least of 3: 10.58 → 1.14); it stays at 2.25 of the Rust's.
No other row moves beyond the noise. **The speed run is to be repeated when it lands, on a quiet machine.**

## 4. A4: the screens

Two throwaway clones at 3f6bfc16, `/Users/dev/Dev/Vulti/vulti-watch-shots-rust` and `-blood`; in both `bindings/ios/VultiFFI.xcframework`: the Rust's (copied from `vulti-watch-rust`), and in the second
`VultiBloodWatch.xcframework` under that name with **the kept wrapper** (steps 1, 3, 4) as `bindings/swift/vulti_ffi.swift` (the entry says the drop-in; I took the one we would use).
`scripts/shots/watch.sh` fails at this commit (no `i18n/`, `baseline-1.md`), so I ran the baseline helper's scratch copy with two more changes: an existing simulator of ours given by `SHOT_UDID`
(BloodIOS-baseline-watch-shots, 47B54BF3-...; none made, none deleted) and the bundle id given (`com.vulti.shotdemo.watch` for the Rust as the script has it, `org.vulti.blood.watch.shotdemo` for Blood). `TMPDIR` in my scratch. Both: exit 0.

| Picture | `watch/same-picture-local.py` |
|---|---|
| 01-ask | differ: 338 pixels in 347,39..383,63 of 416x496 |
| 02-ready | differ: 338 pixels in 347,39..383,63 |
| 03-unlocked | differ: 978 pixels in 299,39..383,63 |
| 04-code | differ: 978 pixels in 299,39..383,63 |

**The same but for the clock** (the box at the top right; the runs were a minute apart). The Blood build holds the Blood library (331 `vb_mac_*`, 0 `uniffi_vulti` in `VultiWatch.debug.dylib`; a Debug build strips nothing).
Pictures: `watch-2/shots-rust/`, `watch-2/shots-blood/`. These four are the script's demo states: they draw the screens and call the core for nothing I know of.

## 5. A3: the engine

The first agent's harness lies in its own scratch; I built one of my own, touching nothing of its folders but reading its 2-line `IrohStub.swift` (copied into my scratch):

```sh
nice -n 15 mac/blood-ffi/build.sh --target macos-arm64 -o <scratch>/harness/lib        # "built 331 functions, 10485896 bytes, sha256 1b5cb93bd9b38c4c"
# Shared/Core and Harness of the clean clone vulti-watch-shots-rust, copied; the tracked drop-in (with public); -D VULTI_RUST
xcrun swiftc -O -wmo -D VULTI_RUST -swift-version 5 -target arm64-apple-macosx14.4 -module-name VultiHarness -I <mod: vb_mac.h as vulti_ffiFFI> -I <CTailcat headers> \
  <Shared/Core and Harness without IrohTest> Harness/main.swift mac/swift/DropIn/vulti_ffi.swift <lib>/libvulti_blood.a -L <CTailcat macos> -ltailcat_macos \
  -framework Security -framework CoreFoundation -framework SystemConfiguration -framework Network -lresolv -o bench-harness      # exit 0, 2 min 25 s
```

It is a plain program on this Mac: loopback TCP only (`HostServer(bonjourName: nil, loopbackOnly: true)`), software keys, temporary folders. It does not touch the real app.

| | Runs | Result |
|---|--:|---|
| `bench-harness --cosigner` (the co-signer tests, then the watch's) | 3 | **3 pass: 90 `ok`, 0 `FAIL`, "all checks passed" each** |
| `bench-harness --watch`, first series | 8 | 6 pass (63 `ok`, 0 `FAIL`); **2 stop with 29 `ok`, 1 `FAIL`** |
| `bench-harness --watch`, second series, by turns with the Rust | 10 | 9 pass; 1 stops the same way |
| the same harness on the **Rust** core (UniFFI's Swift, `libvulti_ffi.a`), `--watch`, by turns | 10 | 8 pass; **2 stop the same way** |

Every failure is the same line, whole: `FAIL  watch: a session that ends while both are in front opens again` (`Harness/WatchTest.swift:227`, an `eventually { ... }` after `link.offerWait = 8`, "long enough again for a busy Mac").
**It fails on the Rust core as often, so it is the busy Mac and the test's waiting, not Blood.** To be run again on a quiet machine before anyone counts it either way.

## 6. A5: phone and watch paired

**Partly: built, paired, installed. Not launched, not driven, and I stopped there on purpose.**

- The iPhone app of `/Users/dev/Dev/Vulti/vulti-watch` (the cloud's `project.py` names it `org.vulti.blood`, "Vulti Blood", `_vultiblood._tcp`; **Rust core**: 1,089 `uniffi_vulti` symbols, 0 `vb_mac_`)
  with the watch app embedded (**Blood**, the kept wrapper: 27 `vb_mac_*`; `org.vulti.blood.watch`, companion `org.vulti.blood`) builds for the simulator: `** BUILD SUCCEEDED **`, 0 errors.
  `CTailcat.xcframework` and `CVultiNet` were copied from `vulti-watch-rust`. `VultiPhone.app` 121,881,514 bytes as built, its program 59,277,392, the embedded watch program 3,108,768.
  ```sh
  cd ../vulti-watch/apple && nice -n 15 xcodebuild -project Vulti.xcodeproj -scheme VultiPhone -configuration Release -destination "generic/platform=iOS Simulator" \
     -derivedDataPath <scratch>/phone-dd ARCHS=arm64 ONLY_ACTIVE_ARCH=NO VULTI_RUST=YES CODE_SIGN_IDENTITY=- build
  ```
- A new iPhone simulator of ours, "BloodIOS-pair-phone" (iPhone 18 Pro, iOS 27.2), `simctl pair`ed with "BloodIOS-watch": the pair `E533F2F9-F0B5-4557-98D9-CF31350A194D`, "active, connected" with both booted.
  `simctl install` of the iPhone app: exit 0. The watch has the kept watch app (installed by `simctl install`, as before).
- **Why I did not launch the iPhone app:** `Shared/UI/AppModel.swift` starts the device's tailcat server "at launch" (`startTailcat()`), and `Shared/Core/Tailcat.swift` reads its relay map from
  `https://tailcat.dev/derpmap.json`. A launch would reach a public relay, which the rules for child sessions forbid, and a simulator cannot be taken off the Mac's network by itself.
  **For the coordinating session:** either the owner allows that traffic for a test vault, or the test build gets tailcat switched off (a change of the checkout's Swift, not made).
  Until then no vault, no joining, no unlock, no seconds. The simulator tool for taps was available to me; I did not use it.

## Errors met, whole

- `watch/Split.swift` as first written: `error: incorrect argument label in call (have 'key:', expected 'share:')` (my mistake; mended). A row of it that kept every share it read ended with
  `Fatal error: from_bytes gave -3, tag 0` after about 70,000 objects: the library's table of held objects was full. The row was mine and is gone; **that the table has an end, and says -3, is worth a line to the library's session** (the wrapper reads any negative answer but -1 and -2 as a malformed result).
- `watch/words-local.py` as first written: `json.decoder.JSONDecodeError: Invalid \escape` on a Swift literal (mended: a literal that does not read is no key).
- A3: the `FAIL` line above. No other error; no build failed.

## For the cloud's scripts and the other sessions

1. `watch/drop-in.sh`: one line after its `cp` of the wrapper: `python3 "$here/internal-wrapper-local.py" "$to/bindings/blood/vulti_ffi.swift"`.
2. `mac/swift`: `wrapper-held-one.patch`, `wrapper-constants.patch`, for the owner of `binding.py` and `Core.swift`. They change no call into the core.
3. The library: `object_end` pulls the suffix list and the list index into a watch (190 KB); `fromBytes`, the short `seal`/`open`, a held object's plain reading (0.19 µs) and the constants (0.02 µs) are slower in C alone than the Rust through Swift; the object table's end.
4. The compiler: no switch for `__blood_blame`; the runtime's pool, profiler and sanitizer start-up are linked into a library that uses none of them.
5. `linux.md`'s size finding (the jump tables in one `.rodata` section) is not what holds the bytes on Mach-O: here it was `public`.

## What I did not do

- The patched `watch/drop-in-local.sh` was not run whole; the cloud's `drop-in.sh` was not patched.
- No Mac app was built; "safe for the Mac" is from reading.
- `mac/swift/generate.sh --check` was not run with the two wrapper patches; the Linux checks (`checks/watch/swift.sh`) were not run: the patches are compiled and run on the watch simulator and (unpatched drop-in) in the harness only.
- `-Osize`: the screens' speed was not timed. LTO was not tried. No wrapper for the watch's types alone.
- The word-list trial: one screen, two languages. Not in any script.
- Step 0's and the bar's sizes are `watch-1.md`'s and `baseline-1.md`'s; I did not rebuild them. The bar's speed is the Rust column of my own runs.
- No quiet machine: every time here was taken under load.
- A4's pictures are the script's four demo states of a Debug build, not a Release build that was driven.
- `arm64_32`, a real watch, `checks/watch/run.sh`: not touched.
- No residue scan, no broken copy of the core: nothing here says "matches" beyond the speed program's own check, the harness and the pictures.

## Files

New in this repository (untracked, nothing committed): `watch/internal-wrapper-local.py`, `watch/smoke-wrapper-local.sh`, `watch/speed-local.sh`, `watch/ab-local.sh`, `watch/Split.swift`, `watch/split.sh`,
`watch/words-local.py`, `watch/same-picture-local.py`; this report; `reports/handoff/ios/watch-2/`: `ledger.csv`, `drop-in-local.patch`, `wrapper-held-one.patch`, `wrapper-constants.patch`,
`why-live-internal.txt`, `shots-compare.txt`, `speed/` (13 files), `shots-rust/`, `shots-blood/` (4 pictures each), 5 pictures of the watch's first screen.
No tracked file was edited.

Outside: `/Users/dev/Dev/Vulti/vulti-watch-shots-rust`, `-blood` (new clones at 3f6bfc16, with libraries copied in; never pushed).
`/Users/dev/Dev/Vulti/vulti-watch` now has the kept wrapper (steps 1, 3, 4) in `bindings/blood/`, and `CTailcat.xcframework` and `CVultiNet` copied into `bindings/ios/` for A5.
Scratch: `/private/tmp/claude-501/s/190793729218/scratchpad/watch2/` (`build-*`, `relink/`, `sp/`, `ab/`, `bin/`, `harness/`, `long-point/`, `long-point-lib/`, `t/` the patched generators, `tmp/`, the logs).

Simulators: "BloodIOS-watch" 25B38530-0CC2-45D6-A9AD-812C60D92E07 (used throughout), "BloodIOS-baseline-watch-shots" 47B54BF3-DF5B-4984-9236-E75C7D723346 (A4),
and a new one, "BloodIOS-pair-phone" 2E5F5D2D-4125-4D05-9154-07857EF46069 (A5), paired with BloodIOS-watch (pair E533F2F9-F0B5-4557-98D9-CF31350A194D).
All three are shut down, none deleted. Simulator.app was never opened (`pgrep -x Simulator`: nothing, each time I looked). Nobody else's simulator was touched.
