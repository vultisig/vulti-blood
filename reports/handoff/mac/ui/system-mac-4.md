# The system part at `5ae75d24` (queue entries 35 and 42)

2026-12-27, 08:49 to 08:53 +04, the Mac session. Apple M5 Max, macOS 26.6, Xcode 27.2. Toolkit: vultisig/blood `vulti/ui-all` at
`5ae75d24`, a new worktree, unmended. vulti-blood main at `728d9799`, not mended. Blood: upstream v0.0.23 built from source here.
Screen unlocked, nobody at the keyboard. All builds in scratch copies.

## Outcome

- **`sysprobe check`: "54 ok, 0 failed", exit 0, twice**, the five `sheet:` lines among them. Nothing on stderr.
- **The probe compiles as written**: no error in its new lines. `parts.m` too, no warning.
- **`mac_smoke_tests`: 7 of 9 as written.** The two failures have one cause: the test program `smoke_mac.m` does not compile for want of
  one import. **With that import in a scratch copy: 9 of 9.** The product's own files (`shell_mac.m`, `a11y_mac.m`, `metal_mac.m`) compile without output.
- **New glyphs: a shared atlas written by the CPU adds 4.0 MB, a render pass 0.8 MB, the copy pass 128.2 MB.**

| Tests | Picked | Passed |
|---|---:|---:|
| `mac_smoke_tests`, as written | 9 | **7** |
| `mac_smoke_tests`, one import added | 9 | 9 |
| `mac_shell_tests` | 28 | 28 |
| `mac_a11y_tests`, `a11y_reach_tests`, `ime_compose_tests` | 40 | 40 |
| `system_tests`, `system_host_tests`, `window_host_tests`, `pkg/ui/app` | 98 | 98 |

## The compile error

Failing: "Mac hosts compile under Apple clang with current and macOS 14 SDK availability and refuse to build without ARC" (line 26) and
"the headless Mac host renders fonts, ..." (line 79), both `1 != 0`, clang's exit code. Six errors, two kinds (all in `system-mac-4/smoke-clang.txt`):

```
pkg/ui/mac/smoke_mac.m:3000:38: error: no visible @interface for 'NSAccessibilityElement' declares the selector 'accessibilityActionNames'
pkg/ui/mac/smoke_mac.m:3035:32: error: no visible @interface for 'NSAccessibilityElement' declares the selector 'accessibilityPerformAction:'
```

The second again at 3039, 3040, 3041 and 3042. Both methods are declared for `NSObject` in `AppKit/NSAccessibility.h`, which the file does not
import. The mend (`system-mac-4/smoke_mac.diff`):

```diff
 #import <Foundation/Foundation.h>
+#import <AppKit/NSAccessibility.h>
 #import <AppKit/NSAccessibilityElement.h>
```

## What `sysprobe check` says now

- No piece of the pictures' mark before a picture; then 6, and "6 by AppKit alone, 6 after Blood's drop".
- "another program got: from Blood's provider every byte, from a plain item every byte".
- "native view at 60 84, 780 by 120; page 2, overlay 4, native view 5 of 6".
- The two runs differ only in the address of the 6 pieces and in 1 MB searched.
- Stripped probe: 1,996,149 bytes (1,813,573 at `be6544f2`; the probe itself grew too).

## `parts .. upload`

Whole output: `system-mac-4/parts-upload.txt`. One run. Load 2.26 just after it. First line: **`unified memory: 1`**.

The last frame's times in ms:

| Step | Added, MB | Now | Frame | nextDrawable | encoding | commit | kernel | GPU |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| nothing drawn | 0.0 | 0.1 | | | | | | |
| quads and glyphs, 20 frames a second | 185.0 | 185.1 | 1.3 | 0.03 | 0.07 | 0.02 | 0.10 | 0.27 |
| **a render pass into the atlas in each frame** | **0.8** | 185.9 | 1.4 | 0.06 | 0.11 | 0.02 | 0.17 | 0.28 |
| **written by the CPU into a shared atlas instead** | **4.0** | 189.9 | 1.4 | 0.06 | 0.12 | 0.03 | 0.16 | 0.26 |
| **a copy pass in its place** | **128.2** | 318.0 | 1.4 | 0.04 | 0.11 | 0.02 | 0.14 | 0.27 |
| no upload any more, drawing goes on | 0.0 | 318.0 | 1.3 | 0.03 | 0.07 | 0.02 | 0.10 | 0.27 |
| the first further half second | 0.0 | 318.0 | 1.3 | 0.04 | 0.09 | 0.03 | 0.19 | 0.27 |
| the second | -128.1 | 190.0 | 1.4 | 0.05 | 0.07 | 0.03 | 0.14 | 0.27 |
| the third to fifth | 0.0 | 190.0 | 1.2 to 1.4 | 0.04 to 0.05 | 0.06 to 0.10 | 0.02 to 0.03 | 0.09 to 0.16 | 0.27 |
| one copy pass a second | 128.1 | 318.0 | 1.3 | 0.04 | 0.07 | 0.02 | 0.10 | 0.27 |
| still | -306.3 | 11.7 | 1.4 | 0.04 | 0.13 | 0.02 | 0.15 | 0.28 |

One frame after a rest, three times each, in the order they came:

| Kind | Added, MB | Frame | nextDrawable | encoding | commit | kernel | GPU |
|---|---:|---|---|---|---|---|---|
| no upload | 178.2 | 13.1, 12.2, 12.9 | 0.08, 0.09, 0.10 | 0.27, 0.27, 0.41 | 0.03, 0.04, 0.05 | 11.24, 10.36, 10.88 | 0.28, 0.28, 0.28 |
| a copy pass | 306.3 | 18.4, 12.7, 19.5 | 0.09, 0.05, 0.09 | 0.41, 0.23, 0.38 | 0.04, 0.03, 0.04 | 17.32, 11.96, 18.42 | 8.07, 4.32, 7.14 |
| a render pass into the atlas | 178.2 | 12.0, 11.5, 12.0 | 0.10, 0.10, 0.09 | 0.35, 0.34, 0.37 | 0.03, 0.03, 0.03 | 10.96, 10.56, 10.86 | 1.23, 0.32, 0.75 |
| written by the CPU | 178.2 | 14.0, 13.8, 12.0 | 0.09, 0.09, 0.09 | 0.30, 0.30, 0.30 | 0.04, 0.04, 0.04 | 12.06, 11.92, 10.42 | 0.28, 0.28, 0.27 |

The text's three questions:

1. **Would another way cost less?** Yes: 0.8 and 4.0 MB against 128.2. 4 MB is also the size of the shared atlas itself (2048 by 2048, one byte each).
2. **Does the copy pass's part go while drawing goes on?** Yes, whole, between half a second and one second into the "half a second later" steps.
   One copy pass a second keeps it.
3. **Is the slow first frame the copy pass's?** Mostly not. Without any upload it still takes 12 to 13 ms, 10 to 11 of them the kernel's. A copy pass
   was slower in two of three (18.4 and 19.5; the third 12.7). Three samples each: too few for a firm figure.

## Not run

`system.md` step 2's links by a bundle and step 5 (a person): not asked for. The ladder and letgo parts of `parts.sh`: `upload` alone was asked for.
The shader test inside `mac_smoke_tests` passes by itself when the Metal toolchain is missing; whether it is here was not looked at.

## Files in `system-mac-4/`

`check-1.txt`, `check-2.txt`, `parts-upload.txt`, `tests-as-written.txt`, `tests-others.txt`, `smoke-clang.txt`, `smoke_mac.diff`, `smoke-mended.txt`.
Local paths are replaced.
