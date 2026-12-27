# Baseline 1: the released app (Rust core) built from source for simulators

Draft. Nothing committed or pushed. Date of run: 2026-12-27.

- Source: `https://github.com/vultisig/vulti` at `3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8` (detached), cloned to `/Users/dev/Dev/Vulti/vulti-watch-rust`. `git status` is clean after all builds (outputs are in ignored folders).
- Tools as installed: Xcode 27.2 (27B52), rustc/cargo 1.100.0 stable, Go 1.27.4, xcodegen 2.49.0, macOS 26.6.
- Scratch: `/private/tmp/claude-501/s/190793729218/scratchpad/baseline/` (`S` below). Logs of every build are there (`build-ios.log`, `xcb-watch-sim.log`, `xcb-watch-device.log`, `xcb-phone-sim.log`, `watch-shots*.log`, `phone-shots.log`).

## 1. Native libraries (repo scripts, unchanged)

| Command (from the clone root, each under `nice -n 15`) | Result | Time |
|---|---|---|
| `sh scripts/build-ios.sh` | exit 0; `bindings/ios/VultiFFI.xcframework` with 5 slices, including `watchos-arm64_arm64_32` | 4 min 10 s |
| `sh scripts/build-tailcat.sh apple` | exit 0; `bindings/ios/CTailcat.xcframework` | 24 s |
| `sh scripts/build-vulti-net.sh apple` | exit 0; `bindings/ios/CVultiNet` | 3 min 20 s |

- arm64_32 was built by the script itself (`RUSTC_BOOTSTRAP=1 cargo build ... --target arm64_32-apple-watchos -Z build-std=std,panic_abort`) because `rust-src` was already installed. Only warning: ``warning: dropping unsupported crate type `cdylib` for target `arm64_32-apple-watchos` ``.
- Installed by me: nothing (no rustup target, component, toolchain or brew package; all six targets and rust-src were present).
- Downloaded: the git clone of the repo; `build-tailcat.sh` cloned its pinned `github.com/tailscale/tailcat` v0.8.0 (commit `b9491c13…`, checked by the script) into `target/tailcat/src`. cargo printed no `Downloaded` line in `build-ios.log` or `build-vulti-net.log` and Go printed no `go: downloading` line (caches were warm).

`libvulti_ffi.a` as built (bytes): ios-arm64 82,555,592; ios-arm64-simulator 82,547,384; macos-arm64_x86_64 166,961,056; watchos-arm64-simulator 82,480,216; watchos-arm64_arm64_32 155,390,768.

## 2. Watch app, watch simulator, Release, arm64

```
cd apple && nice -n 15 xcodebuild -project Vulti.xcodeproj -target VultiWatch -configuration Release \
  -sdk watchsimulator SYMROOT=$S/watch-rust OBJROOT=$S/watch-rust-obj ARCHS=arm64 \
  CODE_SIGN_IDENTITY=- LD_GENERATE_MAP_FILE=YES build
```

`** BUILD SUCCEEDED **` (19 s). The committed `Vulti.xcodeproj` was used as it is (not regenerated from `project.yml`). `OBJROOT` is my addition, to keep intermediates out of the clone.

| What | Bytes |
|---|---:|
| `VultiWatch.app/VultiWatch` as built (arm64, ad-hoc) | 11,255,488 |
| same after `strip -x` (on a copy) | 8,640,544 |
| `VultiWatch.app`, sum of file sizes | 12,693,207 |
| of which `Assets.car` | 141,784 |
| of which `words/` + `*.lproj` | 1,281,669 |
| of which `_CodeSignature` | 8,349 |

Link map (`VultiWatch-LinkMap-normal-arm64.txt`), bytes in the file's sections, zero-fill excluded, summed with a copy of `reports/handoff/mac/baseline-linkmap.py` (unchanged logic):

| Origin | Bytes | Share | of which `__text` |
|---|---:|---:|---:|
| Rust core (`libvulti_ffi.a`) | 6,531,966 | 85.7% | 5,515,584 |
| UniFFI Swift bindings (`vulti_ffi.swift`) | 634,197 | 8.3% | 521,792 |
| The app's Swift | 341,677 | 4.5% | 277,776 |
| Linker synthesized (stubs, unwind info, GOT …) | 102,700 | 1.3% | 0 |
| Swift runtime / system libraries | 12,216 | 0.2% | 0 |
| Other (entitlements blob) | 65 | 0.0% | 0 |
| Sum attributed | 7,622,821 | | |
| Padding not attributed | 2,387 | | |
| Sections total (`__TEXT` 7,413,080, `__DATA_CONST` 94,272, `__DATA` 117,856) | 7,625,208 | | |

- The Swift runtime is not linked in: it comes from the system (`/usr/lib/swift`). The 12,216 bytes are only the stub/pointer entries the map attributes to system dylibs.
- The rest of the 11,255,488 (about 3.6 MB) is `__LINKEDIT` (symbols, which is what `strip -x` removes) and page padding.
- Largest crates inside the Rust core: `vulti_core` 2,957,872; `vulti_ffi` 2,464,748; `libcrux_ml_dsa` 192,980; `std` 186,258; `libcrux_ml_kem` 182,241; `curve25519_dalek` 104,297; `p384` 85,989; `core` 73,913; `p256` 50,178.
- Observation: `apple/Rust.xcconfig` sets `VULTI_RUST = NO` for Release (YES only for Debug) and no `VULTI_RUST` flag appears in the Release build log, yet the whole Rust core is linked. I did not check which code paths the Release watch app actually runs.

## 3. Watch app, device SDK, Release, arm64 + arm64_32, unsigned

```
cd apple && nice -n 15 xcodebuild -project Vulti.xcodeproj -target VultiWatch -configuration Release \
  -sdk watchos SYMROOT=$S/watch-rust-device OBJROOT=$S/watch-rust-device-obj ARCHS="arm64 arm64_32" \
  CODE_SIGNING_ALLOWED=NO LD_GENERATE_MAP_FILE=YES build
```

`** BUILD SUCCEEDED **`. No error. Not installed or run anywhere (no device).

| What | arm64 | arm64_32 |
|---|---:|---:|
| Slice as built (`lipo -thin`) | 11,323,136 | 11,305,608 |
| Slice after `strip -x` | 8,672,832 | 8,830,016 |
| Rust core | 6,537,566 (85.3%) | 6,664,838 (84.9%) |
| UniFFI Swift bindings | 635,701 (8.3%) | 679,445 (8.7%) |
| The app's Swift | 369,179 (4.8%) | 387,689 (4.9%) |
| Linker synthesized | 104,490 | 106,154 |
| Swift runtime / system (stub entries only) | 12,788 | 9,652 |
| Sum attributed | 7,659,724 | 7,847,778 |
| Sections total | 7,662,385 | 7,850,341 |

Fat binary 22,659,720; fat after `strip -x` 17,529,920; `VultiWatch.app` (unsigned, both slices) sum of files 24,089,067.

## 4. iPhone app, iOS simulator, Release, arm64

```
cd apple && nice -n 15 xcodebuild -project Vulti.xcodeproj -scheme VultiPhone -configuration Release \
  -destination "generic/platform=iOS Simulator" -derivedDataPath $S/phone-rust-dd \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=NO CODE_SIGN_IDENTITY=- LD_GENERATE_MAP_FILE=YES build
```

`** BUILD SUCCEEDED **`. The scheme was used instead of `-target` because the app embeds the watch app (another SDK).

| What | As built | After `strip -x` |
|---|---:|---:|
| `VultiPhone.app`, sum of all files | 130,244,141 | n/a |
| `VultiPhone` (main binary) | 59,479,536 | 42,991,360 |
| `PlugIns/VultiAutoFill.appex/VultiAutoFill` | 41,758,080 | 35,586,736 |
| `PlugIns/VultiShare.appex/VultiShare` | 12,233,104 | 9,033,520 |
| `Watch/VultiWatch.app/VultiWatch` | 11,255,920 | 8,640,544 |
| `PlugIns/` total | 56,578,243 | n/a |
| `Watch/` total | 12,693,639 | n/a |

Link map sums (file bytes, zero-fill excluded):

| Origin | VultiPhone | VultiAutoFill | VultiShare |
|---|---:|---:|---:|
| tailcat (Go) | 15,035,492 | 15,034,692 | 0 |
| The target's Swift | 7,866,027 | 910,008 | 686,771 |
| vulti-net (iroh, Rust) | 6,890,536 | 6,852,697 | 0 |
| Rust core (`libvulti_ffi.a`) | 6,208,275 | 6,208,307 | 6,545,729 |
| UniFFI Swift bindings | 655,958 | 636,767 | 633,061 |
| Linker synthesized | 426,078 | 352,554 | 108,331 |
| Sum attributed | 37,124,148 | 30,014,504 | 7,989,067 |
| Sections total | 37,144,518 | 30,023,212 | 7,992,583 |

tailcat also has 33,814,704 bytes of zero-fill (memory, not file size) in the app and in the AutoFill extension. The helper printed `unattributed __TEXT __const 1022579 8434` and `unattributed __TEXT __cstring 138989 7725` for VultiPhone and `unattributed __TEXT __const 916147 5823` for VultiAutoFill (small parts of those sections with no symbol).

## 5. Reference pictures

Folder `reports/handoff/ios/baseline-1/` — 37 PNG, 9.3 MB, none downscaled.

| Subfolder | What | Build | Simulator |
|---|---|---|---|
| `watch-demo/` (5, 416 × 496) | `01-ask`, `02-ready`, `03-unlocked`, `04-code` from the repo's `scripts/shots/watch.sh`; `05-add` is mine, same app launched with `VULTI_SHOT=add` | **Debug**, patched throwaway copy (`com.vulti.shotdemo.watch`) | Apple Watch Series 12 (46mm), watchOS 27.2 |
| `phone-demo/` (30, 1320 × 2868) | 15 screens × light/dark from the iPhone part of `scripts/shots/take.sh` + `loop.sh`: home-novault, setup-qr, key-form, key-picture, list, detail, card, site, health, files, folder, settings, locked, code, vault-name | **Debug**, patched throwaway copy (`com.vulti.shotdemo.phone`), demo vault "atlas" | iPhone 18 Pro Max, iOS 27.2 |
| `release/` (2) | First screen after a fresh install of the unpatched **Release** builds of sections 2 and 4: watch "Add on your iPhone", phone "How Vulti works" sheet | Release, ad-hoc | the same two simulators |

Caveats:
- The demo pictures are of Debug builds of a patched copy (software keys, temporary store, no help buttons), which is what the repo's scripts do; Debug also sets `VULTI_RUST = YES`. They show the released screens' layout, not the Release binary. Only `release/` is the Release binary, and only its first screen.
- `key-form-*` and `key-picture-*` are byte-identical files (the driver did not change the screen between the two shots).
- The watch status bar shows the wall clock (21:43 to 21:47); the phone's is overridden to 9:41 by the script.
- `watch.sh` as committed fails at this commit; whole output:
  ```
  2 Spec validations errors:
  	- Target "VultiWatch" has a missing source directory "/tmp/claude-501/s/190793729218/scratchpad/baseline/tmp/vulti-watch-shots.JX8J6x/i18n/words"
  	- Target "VultiWatch" has a missing source directory "/tmp/claude-501/s/190793729218/scratchpad/baseline/tmp/vulti-watch-shots.JX8J6x/i18n/core.json"
  ```
  It does not copy `i18n/` into its working copy. I ran scratch copies, not the repo's files: `S/scripts/watch-shots.sh` (adds `cp -R i18n $work/`, simulator renamed, shut down instead of deleted, output folder, `nice`) and `S/scripts/phone-shots.sh` (`take.sh` cut after the iPhone run: no Mac scheme, no Mac app launch, no copies into `site/` or `docs/`, simulator renamed and kept). `patch.py`, `project.yml` and `loop.sh` ran unchanged; every `patch.py` anchor matched.

Simulators I created (both shut down, not deleted):

| Name | UDID |
|---|---|
| BloodIOS-baseline-watch-shots | 47B54BF3-DF5B-4984-9236-E75C7D723346 |
| BloodIOS-baseline-phone-shots | 7FFF3294-8265-4D8E-AC2E-E8B4A2D731C7 |

Simulator.app was not running after each run (`pgrep` checked three times). All simulator work was `simctl` only. The two booted iPhones that were there before, and `BloodIOS-first` / `BloodIOS-watch` (which appeared during my run, not mine), were not touched.

## 6. What I did not do / could not do

- No device build was installed or run; the arm64_32 numbers are link-time only.
- No timings, memory or launch measurements of any kind. Sizes only.
- No App Store style size (no archive, no thinning, no compressed/IPA size). All bundle sizes are sums of file sizes of unsigned or ad-hoc simulator/device builds.
- iPhone app for the device SDK (`iphoneos`): not built.
- Mac app and the Mac half of `take.sh`: not built, not run (it opens a window).
- iPhone Duo: no build check, no simulator, no pictures.
- The Release apps were only launched to their first screen; no vault was created in them and no flow was driven (no UI driving allowed, and the Release app has no demo driver).
- `scripts/build-bindings.sh` was not run: the committed `bindings/swift/vulti_ffi.swift` was used. The Release apps started without a UniFFI checksum crash, which is the only check that it matches.
- Whether the committed `Vulti.xcodeproj` matches `apple/project.yml` was not checked (xcodegen was not run on it).
- Whether the Release watch app calls into the Rust core at run time (given `VULTI_RUST = NO`) was not checked.
- The clone keeps about the usual `target/` build output; I did not measure or clean it.
