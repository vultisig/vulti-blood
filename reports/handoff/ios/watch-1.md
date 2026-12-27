# Blood iOS: the Blood core under the released watch app, in the simulator (entry A: A1, A2 and a launch)

DRAFT. 2026-12-27, on the Mac of `setup.md`: macOS 26.6, Xcode 27.2 (27B52), Swift 6.4.2, watchOS 27.2 simulator SDK.
An experiment: nothing ships, no cryptographer has read the ports. No cryptography, format, derivation, nonce, key
handling or random generation was changed, in Blood or in Swift. Nothing was committed or pushed. No signature but ad hoc.
Everything ran at `nice 15` while other agents' builds and simulators ran on this Mac: **times are not clean**.

## Answer

- **The cloud session's scripts ran first time, unchanged**: `watch/drop-in.sh`, `watch/project.py`, `watch/speed.sh`. No error, no fix, no patch.
- **The watch app builds on the Blood core with 0 errors** and starts in a watch simulator: "Add on your iPhone", the key, "26.6 (6)".
- **Size: 9,921,760 bytes as built, 7,384,704 stripped; the app 11,359,491.** Blood's core is 4,675,914 of it, the wrapper 1,612,890, the app's own Swift 355,339.
- **Yes, the map holds what the watch never calls: all 331 functions**, `vb_mac_plan_code_import` and 199 symbols of `picture.gallery` among them. **The cause is not Blood's tables but the wrapper's word `public`**: Swift marks each public declaration "no dead strip", so each of the 331 wrappers is kept and keeps its C function. The linker does strip Blood's code otherwise (1,231,766 bytes of it are dead-stripped already).
- **A trial with the same wrapper, `public` taken off (not the drop-in; scratch only): 3,124,432 bytes as built, 2,147,280 stripped**; 27 functions left, Blood's core 1,302,309.
- **Speed (A2), simulator: Blood is faster in 10 of 16 rows, slower in 6.** `cosignUnlock` 0.31 of the Rust's time. No `FAILED`.

## Which scripts gave what

I first wrote my own (the cloud's had not landed): now `watch/drop-in-local.sh`, `watch/project-local.py`, `watch/calls.py`, `watch/Smoke.swift`, `watch/smoke.sh`.
Then the cloud's arrived and I ran those on a fresh state of the checkout. **Both ways give the same program** but for names (below).

| | Cloud's scripts | Mine (`-local`) |
|---|---|---|
| Calls check | `checks/watch/calls.py`: 14 files; 23 calls in 34 places, 30 types; 0 not in the drop-in | `watch/calls.py`: 14 files, 23 calls, 28 C functions with `object_end` and `interface_version`, header 331, library defines 331, missing 0 (`watch-1/calls.txt`) |
| Library | 10,480,504 bytes, sha256 `a6d4f32ded6cd6c0` | the same bytes, the same hash (built three times in all) |
| Program as built | **9,921,760** | 9,921,664 |
| after `strip -x` | **7,384,704** | 7,384,704 |
| `VultiWatch.app`, sum of its 28 files | **11,359,491** | 11,359,389 |
| Link map by part | identical to mine | table below |
| Warnings | `ld: warning: search path '../bindings/ios' not found` (the watch's `FRAMEWORK_SEARCH_PATHS` is left as it was) | none of ours |
| Files changed in the checkout | 17 (`watch-1/checkout-cloud.diff`): also the iPhone's names, `_vulti._tcp` to `_vultiblood._tcp`, display name "Vulti Blood" | 4 (`watch-1/checkout-local.diff`): the watch target only |
| Screenshot | `watch-1/watch-blood-cloud-scripts.png` | `watch-1/watch-blood-local-scripts.png` |
| Speed | `watch/speed.sh`: the table below | not written; `watch/smoke.sh` only |

Of the watch's own 14 Swift files the cloud's `project.py` changes two lines: the keychain's service name in `Watch/WatchModel.swift`
(`org.vulti.app.watch` to `org.vulti.blood.watch`; mine does the same) and `serviceType` in `Shared/Core/Wire.swift`. Names only.

**How the cloud's scripts were run without writing into this repository:** they put their output in `<repository>/target/watch`,
with no way to say otherwise. I ran them through a folder of symbolic links to the repository's contents in my scratch
(`<scratch>/mirror`), so `target/` landed there. Nothing of theirs was edited. They do not `nice`; I ran each under `nice -n 15`.

## Commands that matter

```sh
export PATH=/Users/dev/Dev/Vulti/blood-out/all-0.0.23:$PATH BLOOD_STD_STORE=<scratch>/../vb-ios/std   # blood 0.0.23 (#a6b7e1c4, store vintage #ce5d0f30)
git clone https://github.com/vultisig/vulti ../vulti-watch && git -C ../vulti-watch checkout --detach 3f6bfc16
nice -n 15 <scratch>/mirror/watch/drop-in.sh ../vulti-watch watchos-sim-arm64            # the cloud's
(cd ../vulti-watch/apple && nice -n 15 xcodebuild -project Vulti.xcodeproj -target VultiWatch -configuration Release -sdk watchsimulator \
   SYMROOT=<scratch>/cloud-build/sym OBJROOT=<scratch>/cloud-build/obj ARCHS=arm64 VULTI_RUST=YES CODE_SIGN_IDENTITY=- LD_GENERATE_MAP_FILE=YES build)
cp -R ../vulti-watch-rust/bindings/ios/VultiFFI.xcframework ../vulti-watch/bindings/ios/   # the Rust library, built by the baseline helper; read only there
nice -n 15 <scratch>/mirror/watch/speed.sh ../vulti-watch 25B38530-0CC2-45D6-A9AD-812C60D92E07
```

The target's name is `watchos-sim-arm64`, as `plan.md` says. The existing std store served it; none was built for the watch.

## Step 2: the library

| | |
|---|---|
| `mac/blood-ffi/build.sh --target watchos-sim-arm64`, unchanged | exit 0, "built 331 functions, 10480504 bytes", 31 s wall (110 s user) |
| After `strip -x` (a copy) | 8,452,672 bytes |
| What it is | one archive of one object (`prelink.o`), arm64, `platform 9` (watchOS simulator), `minos 10.4`, `SUBSECTIONS_VIA_SYMBOLS` |
| Header | the generated `vb_mac.h` is `mac/swift/Sources/CVbMac/vb_mac.h` without that file's four runtime declarations (`vulti_blood_thread_enter` ...) |
| Undefined names | 83, all from outside (`watch-1/undefined-outside.txt`); nothing on `nm`'s stderr |
| Against the SDK | `xcrun -sdk watchsimulator clang -target arm64-apple-watchos10.4-simulator -dynamiclib -Wl,-all_load libvulti_blood.a`: **exit 0, no output: all 83 resolve.** The trial library was deleted, not run |

Errors: none.

## Step 3: the app

`** BUILD SUCCEEDED **`, 0 errors, at the first try with either set of scripts. 34 s (mine), 54 s (the cloud's), both under load.

- `nm`: `T _vb_mac_cosign_unlock` is there; `uniffi_vulti` and `rust_`: 0 lines. 331 of 331 `vb_mac_*` are defined in the program.
- arm64, `platform 9`, `minos 10.4`, ad-hoc signature, `org.vulti.blood.watch`, companion `org.vulti.blood`, no team.
- Links the system's Foundation, SwiftUI, WatchKit, WatchConnectivity, CryptoKit, Security, LocalAuthentication, Network, Combine, UIKit (weak) and Swift's own libraries. No Rust, no tailcat, no iroh.

The link map, by `reports/handoff/mac/baseline-linkmap.py` (bytes of the sections that fill the file; the two builds agree to the byte):

| Part | Bytes | Share | of it `__text` |
|---|--:|--:|--:|
| Blood core (`libvulti_blood.a`) | 4,675,914 | 69.5% | 3,780,044 |
| Wrapper (`vulti_ffi.swift`; the helper calls the row "UniFFI bindings") | 1,612,890 | 24.0% | 1,494,704 |
| The app's Swift (14 files) | 355,339 | 5.3% | 289,920 |
| Linker's own | 70,630 | 1.0% | 0 |
| System stubs (all `.tbd` and `.dylib` rows) | 12,243 | 0.2% | 0 |
| Sum; padding not given to a part | 6,727,016; 89,876 | | |

Of the Blood part, `__TEXT,__blood_blame` (the table for crash reports) is 203,254 bytes.
Beside the program the app holds: the words of ten languages 1,277,839, `Assets.car` 141,784, `core.json` 3,319.

### Functions the watch never calls

The linker's own answer (`-why_live`, a second link into scratch; `watch-1/why-live.txt`):

```
_vb_mac_plan_code_import from libvulti_blood.a[2](prelink.o)
  _$s10VultiWatch5VBMacO14planCodeImport...Tf4nnd_n from .../vulti_ffi.o
    _$s10VultiWatch14planCodeImport7entries5codes...F from .../vulti_ffi.o
```

The chain ends at the wrapper's public Swift function, which nothing calls. `nm -m vulti_ffi.o` says why it is a root:
`(__TEXT,__text) external [no dead strip] _$s10VultiWatch14planCodeImport...`; 3,991 symbols of that object carry the mark.
Tried and of no use: linking with `-exported_symbol _main` (the same section bytes; only the export table shrinks: 9,768,224 as built).
This Swift has no flag to leave the mark off (`swiftc -frontend -help-hidden` names none).

**Trial, scratch only, not the drop-in:** the same wrapper with the access word `public` removed from its declarations (a `perl` line;
the copy in the checkout was put back and compared equal to `mac/swift/DropIn/vulti_ffi.swift` afterwards). Same build command:

| | Drop-in as it is | Wrapper without `public` |
|---|--:|--:|
| Program as built | 9,921,664 | **3,124,432** |
| after `strip -x` | 7,384,704 | **2,147,280** |
| `VultiWatch.app` | 11,359,389 | 4,562,157 |
| Blood core in the map | 4,675,914 | 1,302,309 |
| Wrapper | 1,612,890 | 249,071 |
| The app's Swift | 355,339 | 352,860 |
| `vb_mac_*` functions | 331 | 27 (the watch's 28 less `own_identity`, which nothing calls) |
| `picture.gallery` symbols | 199 | 0 |
| `__blood_blame` | 203,254 | 39,355 |

That program was built, measured, and NOT run. The change belongs to the owner of `mac/swift/App/binding.py`
(a form of the file without `public`, for a target that compiles it into the app itself, as the watch and the iPhone do). I wrote no patch for it.

## Step 4: the simulator

My own, made and run headless: **"BloodIOS-watch", UDID `25B38530-0CC2-45D6-A9AD-812C60D92E07`**, Apple Watch Series 11 (46mm),
watchOS 27.2. Now shut down, not deleted. Simulator.app was not opened; nobody else's simulator was touched.

- `simctl install`, `simctl launch org.vulti.blood.watch`: both exit 0, for each of the two builds. The process stayed up; no fault in its log.
- **On the picture** (both builds, the same but for the clock): black screen, the clock top right, the sand-coloured key, "Add on your iPhone" in white, "26.6 (6)" in grey below.
  It is not "Set a passcode": the app took the simulator as having one, so it made its identity at this launch. I did not prove from outside that this went through Blood.
- **`watch/smoke.sh` (mine)**: a plain program over the drop-in and the library, run with `simctl spawn`: `newPqIdentitySeed: 32 bytes, two differ: true; first call 0.000528792 seconds, then 2.257792e-06 seconds a call over 1000`, `cosignerFirstId 6, cosignerLastId 15`, `smoke: ok`. So the Blood core runs in the watch simulator.

### A2, speed: `watch/speed.sh` (the cloud's), unchanged

Microseconds, the median of three runs' medians, the two programs by turns, in my simulator. NOT "with nothing else running": other agents' work ran, and it was at `nice 15`. Whole output: `watch-1/speed.txt`. No run said `FAILED`.

| Call | Rust, µs | Blood, µs | Blood / Rust |
|---|--:|--:|--:|
| cosignerFirstId and cosignerLastId | 0.01 | 0.06 | 6.00 |
| splitQr, with a vault's name | 1.01 | 0.22 | 0.22 |
| readOffer | 24.28 | 12.95 | 0.53 |
| SessionResponder.init, pinned, and response | 1062.73 | 449.45 | 0.42 |
| a whole session, both ends | 2517.53 | 1345.77 | 0.53 |
| openEnrollPart | 98.18 | 87.73 | 0.89 |
| enrollCosigner | 1091.70 | 388.07 | 0.36 |
| KeyShare.fromBytes | 4.24 | 6.43 | **1.52** |
| KeyShare.toBytes | 4.49 | 2.33 | 0.52 |
| KeyShare.deviceId, epoch, vaultPublicKey | 0.50 | 10.92 | 21.84 |
| cosignUnlock | 1038.24 | 319.12 | 0.31 |
| SecureSession.seal, 300 bytes | 1.54 | 1.87 | **1.21** |
| SecureSession.open, 300 bytes, with the phone's seal | 3.13 | 3.70 | **1.18** |
| SecureSession.seal, 60000 bytes | 189.32 | 40.90 | 0.22 |
| SecureSession.open, 60000 bytes, with the phone's seal | 377.91 | 80.86 | 0.21 |
| newPqIdentitySeed | 0.59 | 2.27 | 3.85 |

**Findings: three rows over 1.00 that Linux did not have** (bold): `KeyShare.fromBytes` and the 300-byte `seal` and `open`. The other three are the ones `linux.md` names. One run under load: to be repeated on a quiet machine before anyone leans on the three.

Its two test programs (`-dead_strip`, not stripped): rust 10,204,128 bytes, blood 8,887,904.
`speed.sh` prints, for each: `clang: warning: using sysroot for 'macOS 27.2' but targeting 'arm64-apple-watchos10.4.0-simulator' [-Wincompatible-sysroot]`. They linked and ran all the same.

## For the cloud's scripts (no patch was needed; none written)

1. `drop-in.sh` and `speed.sh` write into `<repository>/target/watch` only: an `-o` or a variable would spare the mirror.
2. `project.py` leaves `"../bindings/ios"` in the watch's `FRAMEWORK_SEARCH_PATHS`: one linker warning when that folder is absent. Mine sets `../bindings/blood`.
3. `speed.sh`: the sysroot warning above.
4. `mac-entries.md` builds with `SYMROOT=/tmp/...`; I used my scratch, and `OBJROOT` there too, or Xcode writes `apple/build` into the checkout.

## What I did not do

- **The Rust program's size (A1's other half)**: the baseline helper's, in `vulti-watch-rust`; see its report. I only copied its `VultiFFI.xcframework` for `speed.sh`.
- A3 (the engine's harness), A4 (the app's four screens by `scripts/shots/watch.sh`), A5 (phone and watch paired): not started.
- `checks/watch/run.sh`, `swift.sh`, `talk`: not run. `arm64_32` and `watchos-arm64` (a real watch): not built.
- No joining, no unlock, no vault: the app was only started. Nothing was tapped.
- No residue scan, no broken copy: nothing here claims "matches" beyond `speed.sh`'s own check.
- The trial program without `public` was not run.

## Files

In this repository (all untracked, nothing committed): `watch/calls.py`, `watch/drop-in-local.sh`, `watch/project-local.py`, `watch/Smoke.swift`,
`watch/smoke.sh`; this report; `reports/handoff/ios/watch-1/`: `calls.txt`, `undefined-outside.txt`, `why-live.txt`, `speed.txt`,
`checkout-cloud.diff`, `checkout-local.diff`, the two pictures.
The checkout `/Users/dev/Dev/Vulti/vulti-watch` is left as the cloud's scripts made it, with the Rust `VultiFFI.xcframework` copied in. Never pushed.
Scratch: `/private/tmp/claude-501/s/190793729218/scratchpad/watch/` (`cloud-build/`, `build/` mine, `build-internal/` the trial, the logs, `mirror/`).
