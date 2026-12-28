# The shaders compiled when the app is built, not at its first start (DRAFT)

2026-12-27/28, on the Mac, headless (`simctl` only; Simulator.app and Xcode never opened). Compiler `blood-out/all-0.0.23`, toolkit
`vulti/ui-ios` at 1137f818 plus the patch below, Xcode 27.2 SDKs, Apple's Metal toolchain 32023.922 (27B47), runtime iOS 27.2. My own
simulator "BloodIOS-opt" (`6C4D9481-95BB-478B-A3B5-1ACC44CABD60`), the app uninstalled from it and it shut down at the end, not deleted.
EXPERIMENT, no vault but the scripts' test vault. Nothing committed, nothing pushed. No cryptographic code touched. No download, no new dependency.

## Answer

| process made → first frame drawn by the GPU, median [min..max], n=10 | before | after | change |
|---|---:|---:|---:|
| First launch after a fresh install, run 1 (load 24 to 93) | 875 [836..1235] | 468 [449..587] | **-407 ms** |
| First launch after a fresh install, run 2 (load 10 to 13) | 857 [840..1043] | 459 [449..471] | **-398 ms** |
| Cold launch with Metal's cache warm, run 1 (load 22 to 57) | 288 [277..300] | 284 [269..297] | inside noise |
| Cold launch with Metal's cache warm, run 2 (load 10 to 14) | 288 [286..297] | 279 [270..286] | inside noise (opt-1: under 8 ms is no finding) |

- **A first launch after an install is about 400 ms shorter** (857 → 459 ms). Of the 565 to 575 ms that the shaders and the first pipeline
  took, **about 170 ms remain**: with the library in the bundle Metal still turns it into the GPU's own code on the first launch (and keeps
  that in its cache, where it takes 2 to 3 ms after). So opt-1's "590 ms" is not all gone: about 70% of it is.
- **A launch with the cache warm did not change.**
- **The first screen is byte-identical** before and after (`cmp`, clock at 9:41): the fresh-install screen (the "How Vulti works" sheet)
  in 59 of 60 pictures and the cached one (home) in all 12. The one other picture is a "before" launch in the most loaded round, and differs
  only by iOS's own home bar at the bottom (6,452 pixels, `pictures/fresh-before-round8-with-home-bar.png`); nothing of ours.
  The build without marks, fresh, gives the same picture too.
- **`first.txt` (FRESH=1) and `again.txt` pass on the new build**: `run.sh` exit 0, both to `drive: end`, first.txt 51 steps done to
  "until Unlock: done" as in stage 2 (`opt-2/logs/first-script.txt`, `again-script.txt`).
- Cost: one file of 110,905 bytes in the simulator's bundle (110,553 for a phone); the binary is 64 bytes larger.

## What was changed

1. **Toolkit, `pkg/ui/mac/metal_mac.m`** (`open_ui_pipelines`, where `source_library` → `newLibraryWithSource:` was the only way on iOS):
   on iOS it first looks in the app's bundle for `blood-ui-shaders-<SHA-256 of the shader text>.metallib`, loads it
   (`newLibraryWithURL:`) and makes the first pipeline from it. If the file is not there, does not load, or the pipeline fails, it
   compiles the text as before. The hash is of the text the host has in it (`shaders_msl.h`), so a library made from another text has
   another name and is simply not found. CommonCrypto's SHA-256 is imported for iOS as it was for the Mac (a name of a file, not cryptography of ours).
2. **Toolkit, new `pkg/ui/ios/build-metallib.sh sim|device MIN OUT`**: the same two files in the same order (`ui_types.metal.inc`,
   `shaders.metal.inc`) through `xcrun -sdk iphonesimulator|iphoneos metal -fmetal-math-mode=safe -Wall -Werror` and `metallib`, into OUT
   under that name. Exit 3 when the Mac has no Metal toolchain. Nothing is checked in: the text stays the single truth.
3. **`ios/ui_shell/build.sh`**: calls that script for the bundle, before signing. `VB_METALLIB=1`: the build fails without the library.
   `VB_METALLIB=0`: left out. Unset: made where the Mac can, else a line says the shaders will be compiled at the first start and the
   build goes on as before. A toolkit without the script (the pinned commit, without `UI_TREE`) counts as "cannot".

Seen:
- `VB_METALLIB=1`, sim and device: both build; the two libraries have the same name (same text), 110,905 and 110,553 bytes.
- No toolkit (pretended: a script that answers 3): with `VB_METALLIB=1` the build ends 1 with "VB_METALLIB=1, and this Mac has no Metal
  toolchain"; unset, it builds and the bundle has no library (`logs/build-nm-*.txt`).
- The fall-back, each a fresh install in the simulator, with the first frame reached, the same picture, no crash: file absent; 110,905
  random bytes; the first half of the real file; an empty file; the Mac's `shaders.metallib` under the name. All five compiled the text
  (`tools/fallback.json`). With the patched host and no file, the times are the "before" ones (860 against 857, 284 against 288):
  looking for the file costs 0.8 ms.
- `metal_mac.m` still reads for macOS (`clang -fsyntax-only`, no Mac app built or run).

## How it was measured

As opt-1: process made by the kernel (`p_starttime`) to the first frame's command buffer completed, by the toolkit's `START_STEP` lines
(`BLOOD_UI_START=1`), turned on for iOS in a scratch copy of the toolkit with two more marks (`patches/measurement-only-marks.patch`,
not for a shipped build). Both measured builds carry the marks and are `build.sh sim` builds with the bundle id `org.vulti.blood`.

- **before**: toolkit at 1137f818, no library. **after**: patched toolkit, `VB_METALLIB=1`. A third, **absent**: the "after" app with
  the library taken out and signed again.
- **Fresh**: by turns before, after, absent; each turn `simctl uninstall`, install, one launch; 10 turns. **Cold**: by turns; install
  over, one launch thrown away, 5 launches (app ended, 1.5 s rest); 2 turns, so 10 each. A picture after each fresh launch and each thrown-away one.
- The whole was run twice. **Load**: 1-minute average 24 to 93 during run 1 (other sessions' builds and tests on the Mac, and at the
  very start over 200, when only single trial launches were made), 10 to 14 during run 2. Run 2 is the cleaner; both agree.
- Stages of a fresh launch, medians of run 1: device there at 220 ms in both; shaders and first pipeline 575 → 172 ms; the page's other
  pipelines 18 ms in both.
- Not measured: a real phone; anything after the first frame.

## Could the Mac host take the same step? It already has (by reading only)

`pkg/ui/mac/build-metallib.sh` compiles the same two files for macOS 15 (`-std=metal3.2 -fmetal-math-mode=safe`), and the result is
checked in as `shaders.metallib` and put INTO the binary (`shaders_metallib.inc`, `#embed`) with the SHA-256 of the text; `open_ui_pipelines`
compares that hash with the text's and loads the bytes with `newLibraryWithData:`, else compiles the text. `build-shaders.sh` and
`mac_smoke_tests.blood` run `build-metallib.sh --check`, so a stale library fails the checks. Nothing to add on the Mac. What a Mac's
first launch still pays is what the iPhone still pays here: Metal's own step from the library to the GPU's code, kept in its cache after.

The iPhone could do it the Mac's way instead (two checked-in libraries, in the binary): then no Mac that builds the app needs the Metal
toolchain, at the price of two generated files in the toolkit that must be remade at every shader edit. I took the build-time way because
the task asked for it; which is the toolkit's to decide.

## For the coordinator and the owner

- **The 170 ms that remain** could only go with a Metal binary archive (the GPU's code itself shipped, per device family). Not tried: it
  cannot be made for a phone here, and whether the simulator takes one I did not look.
- **Language and math**: the library is compiled for the app's lowest iOS (17.4, so that 17.4 can load it; the language is the
  compiler's default for it) with safe math. A compile at run time uses the running system's newest language, and on iOS 17 the host asks for
  `fastMathEnabled = NO` and not the safe mode. On iOS 27.2 the pictures are the same to the byte; **on iOS 17 and on a real GPU nothing
  was looked at**, and the Mac's script notes that those two math settings round edges differently. `build.sh` passes 17.4 as a literal
  beside its `-target`; if the lowest iOS moves, both must.
- **A phone**: the device build has the library, but it was never loaded on a phone (no device, not signed). If a phone's Metal refuses
  it, the text is compiled as before.
- The toolkit's live reload and its tests still compile the text; untouched.
- `workspace.sh` takes the toolkit from the pinned commit unless `UI_TREE` is set, so **until the toolkit patch is on `vulti/ui-ios` and
  the PIN moves, a build without `UI_TREE` has no library** (and says so; with `VB_METALLIB=1` it fails).
- The toolkit's own tests (`ios_surface_tests`, the Mac smoke tests) were **not run** with the patch; `check/check.sh` does not read `metal_mac.m`.

## Files

- `ios/ui_shell/build.sh`: changed, uncommitted. As a patch: `opt-2/patches/ui_shell-build.patch`.
- Toolkit clone `blood-ios-src` (branch `vulti/ui-ios`), uncommitted: `pkg/ui/mac/metal_mac.m` changed, `pkg/ui/ios/build-metallib.sh`
  new. As one patch, `-p1`: `opt-2/patches/toolkit-ios-metallib.patch`.
- `opt-2/patches/measurement-only-marks.patch`: the timing marks, on top of the toolkit patch. Not for shipping.
- `opt-2/tools/launches.py` and the raw times `fresh-1.json`, `fresh-2.json`, `cold-1.json`, `cold-2.json`, `fallback.json`.
- `opt-2/logs/`: the two measuring runs as printed, the builds' own lines, the two scripts' steps.
- `opt-2/pictures/`: fresh and cached, before and after (two pairs of identical files), and the one picture with iOS's home bar.
- Scratch (not kept): `/private/tmp/claude-501/s/190793729218/scratchpad/ios-opt2/`.
