# Baseline sizes: the Mac app as it is today

The "sizes" part of step 1 of `FIRST-BUILD.md`. Measured 2026-12-26.

- Commit: `vultisig/vulti` 3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8, no source change.
- Configuration: Release, arm64 only, `VULTI_RUST = NO` (the project's Release
  default: the Swift code answers where both exist; the Rust core is linked all the same).
- The app was built, never launched. It is not signed with an identity
  (linker's ad hoc signature on arm64, no entitlements), so a distributed
  build has somewhat more signature data.

All sizes are bytes. "MB" is not used. Three states:

- **As built**: what `xcodebuild build` leaves. Xcode did not strip
  (`DEPLOYMENT_POSTPROCESSING = NO` in a plain build).
- **`strip -x`**: local symbols removed. Use this column for comparisons.
- **`strip`**: no options, all symbols it can remove. Nearest to the project's
  archive setting (`STRIP_STYLE = all`, `STRIP_SWIFT_SYMBOLS = YES`); no archive
  was made, so this is not a measurement of one.

## The bundle and its executables

| Item | As built | `strip -x` | `strip` |
|---|---:|---:|---:|
| **Vulti.app, sum of file sizes** | 77,776,280 | **57,768,072** | 53,681,512 |
| Vulti.app, `du -sk` (KiB) | 76,148 | 56,612 | 52,620 |
| **Main executable** `MacOS/Vulti` | 60,966,216 | **44,261,656** | 40,780,504 |
| `MacOS/vulti-mcp` (MCP helper) | 114,104 | 96,040 | 96,008 |
| `MacOS/vulti-native-host` | 87,648 | 76,400 | 76,368 |
| AutoFill executable `VultiMacAutoFill` | 12,489,648 | 9,229,520 | 8,624,176 |
| Safari executable `VultiSafari` | 93,000 | 78,792 | 78,792 |
| AutoFill extension, whole `.appex` | 14,403,998 | 11,143,870 | 10,538,526 |
| Safari extension, whole `.appex` | 355,481 | 341,273 | 341,273 |

The bundle has no dynamic library or framework of its own: the Rust core,
tailcat and iroh are linked statically into the main executable.

## What the main executable is made of (link map)

Bytes of file-backed sections, by the object file the linker took them from.
Stripping does not change these.

| Part | Bytes | Share | Of it machine code (`__text`) |
|---|---:|---:|---:|
| libtailcat (Go) | 15,205,868 | 39.8% | 6,108,340 |
| Swift, the app's own code | 8,590,875 | 22.5% | 7,180,396 |
| libvulti_net (iroh and what it brings) | 6,994,527 | 18.3% | 4,543,864 |
| libvulti_ffi (Rust core) | 6,198,003 | 16.2% | 5,263,192 |
| Swift, UniFFI bindings (`vulti_ffi.swift`) | 659,869 | 1.7% | 547,248 |
| Made by the linker (unwind info, ObjC stubs) | 431,244 | 1.1% | 0 |
| Stubs and pointers to system libraries | 39,924 | 0.1% | 0 |
| Not attributed (padding between symbols) | 56,488 | 0.1% | 35,560 |
| **All file-backed sections** | **38,176,798** | 100% | 23,678,600 |
| Rest of the `strip -x` file (symbol and string tables, fixups, signature, page rounding) | 6,084,858 | | |

Read with care:

- **The Rust standard library is counted once, under iroh.** Both Rust
  libraries carry it and the linker kept most of iroh's copy (`std` and `core`
  there: 334,256). The core alone, in the AutoFill extension, where there is
  no iroh, is **6,545,180** (5,523,748 of code). So removing iroh should save about
  6.6 million bytes of sections, not 7.0: an estimate, not a build.
- Go's line table (`__gopclntab`, 5,907,210) and type data (`__go_type`,
  2,159,856) are over half of tailcat's share; `strip` does not remove them.
- Tailcat also reserves 33,815,968 bytes of zero-filled memory (address space, not
  in the file and not resident until touched).
- The as-built file's extra 16,704,560 bytes over `strip -x` are symbols; they are not
  attributed to a library here.

Largest crates by the object's own crate (generic code counts where it was instantiated):

- iroh's library: iroh 1,397,793; noq_proto 852,474; reqwest 627,109; rustls 609,272;
  h2 363,303; vulti_net (ours) 310,743; n0_dns_resolver 302,758; std 224,387; iroh_relay 187,876.
- Rust core: vulti_core 2,975,044; vulti_ffi 2,464,346; libcrux_ml_dsa 185,408;
  libcrux_ml_kem 170,533; curve25519_dalek 103,915; p384 85,989; p256 50,182; frost_ed25519 41,700.

AutoFill executable, file-backed sections 8,120,747: Rust core 6,545,180; Swift 775,221;
bindings 638,164; the rest 162,182. No tailcat and no iroh.

## The static libraries (arm64)

Inputs to the link; most of their content is not in the app.

| Library | As built | `strip -x` |
|---|---:|---:|
| `libvulti_ffi.a` | 82,712,544 | 19,610,736 |
| `libvulti_net.a` (iroh) | 121,891,600 | 30,765,976 |
| `libtailcat_macos.a`, arm64 slice | 20,320,888 | not possible (1) |
| `libtailcat_macos.a`, universal, as copied | 39,798,656 | not done |

(1) `strip`: "string table not at the end of the file (can't be processed)" for `go.o`.
It was already built with Go's `-ldflags "-s -w"`.

## Resources

| Item | Main app | AutoFill | Safari |
|---|---:|---:|---:|
| All of `Resources` | 1,844,932 | 1,911,762 | 260,852 |
| Translations, `words/` (11 files, English included) | 1,277,839 | 1,277,839 | 0 |
| `core.json` | 3,319 | 3,319 | 0 |
| System-prompt translations (`*.lproj`, 10) | 3,718 | 0 | 0 |
| Images: `Assets.car` | 263,000 | 263,000 | 0 |
| Images: `AppIcon.icns` | 36,204 | 367,604 | 0 |
| Browser extension files | 260,852 | 0 | 260,852 |
| ONNX models | none | none | none |

The Mac app ships no ONNX model. The repository's two (`android/ocr/det.onnx` 2,423,224 and
`rec.onnx` 8,967,018) are not in this bundle.

## arm64 only or universal

| Item | Here |
|---|---|
| The app and every executable in it | arm64 only |
| `VultiFFI.xcframework` | one slice, `macos-arm64` |
| `CVultiNet/macos/libvulti_net.a` | arm64 only |
| `CTailcat.xcframework` | copied whole: macOS arm64 + x86_64, and the iOS slices |

A Release build with the project's own settings is universal (arm64 + x86_64), so the
shipped app is larger than this.

## Tools

macOS 26.6 (25G72), Apple M5 Max; Xcode 27.2 (27B52), SDK macosx27.2; Swift 6.4.2
(swiftlang-6.4.2.1.9); rustc 1.100.0 (0ef1bc386), cargo 1.100.0; xcodegen 2.49.0; Go 1.27.4
(recorded in the tailcat library). Deployment target 14.0; Swift `-O`, whole module.

## Commands

`W` is the worktree, `S` the scratch folder, `M` the main checkout (read only).

```sh
cd "$W" && . scripts/env.sh
CARGO_TARGET_DIR="$W/target" cargo build -j 6 --release --offline --locked \
  -p vulti-ffi --target aarch64-apple-darwin
MACOSX_DEPLOYMENT_TARGET=14.0 cargo build -j 6 --release --offline --locked --lib \
  --manifest-path "$W/crates/vulti-net/Cargo.toml" --target aarch64-apple-darwin
# headers/: bindings/swift/vulti_ffiFFI.h, and .modulemap as module.modulemap
xcodebuild -create-xcframework -library "$W/target/aarch64-apple-darwin/release/libvulti_ffi.a" \
  -headers "$S/headers" -output "$W/bindings/ios/VultiFFI.xcframework"
# bindings/ios/CVultiNet/macos: libvulti_net.a, Headers/{vulti_net.h,module.modulemap}
cp -R "$M/bindings/ios/CTailcat.xcframework" "$W/bindings/ios/"

xcodebuild -project "$W/apple/Vulti.xcodeproj" -scheme Vulti -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath "$S/dd" -jobs 6 \
  -disableAutomaticPackageResolution ARCHS=arm64 ONLY_ACTIVE_ARCH=NO \
  CODE_SIGNING_ALLOWED=NO LD_GENERATE_MAP_FILE=YES build

strip -x <each of the five executables, in a copy of the bundle>
strip    <the same, in a second copy>
find Vulti.app -type f -exec stat -f %z {} + | awk '{s+=$1}END{print s}'
du -sk Vulti.app
lipo libtailcat_macos.a -thin arm64 -output libtailcat_arm64.a
```

The link map (`Vulti-LinkMap-normal-arm64.txt`) was summed by a short script: every live
symbol's size, grouped by its object file's library; zero-filled sections left out.

## Notes

- **tailcat was copied, not built here**, from the main checkout's `bindings/ios`. Its source
  folder there is at the pinned commit b9491c13c63925af4119aca70bd21b1691ff3d5b with no local
  changes. That the library came from that source rests on this and on the Go version matching.
- **xcodegen was run** and its project differs from the committed one only in generated
  identifiers and the worktree's folder name. The committed project was put back and is
  what was built; the worktree is clean in git.
- **The build registered the app with Launch Services**, as Xcode always does, under the real
  app's bundle id. That entry was removed right after (`lsregister -u`, this path only) and
  checked gone; the installed app's entries are still there. Any later build repeats this.

## Not done

- No launch, no timing, no feature list (other parts of step 1).
- No x86_64 or universal build; no archive, signing or notarization.
- No build without iroh or tailcat: their shares come from the link map only.
