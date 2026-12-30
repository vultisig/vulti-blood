# Standalone watchOS presentation fixture

**A preview, not the watch app.** The app is made by `watch/drop-in.sh`: the released SwiftUI over the Blood core.

The default preview uses four fixed, public examples. A second entry point
accepts localized display text. Both paths run without a paired model,
phone session, credentials, device checks or live approvals. The existing
paired watch application is separate.

The Blood scene in `scene.blood` calls `watch_view.draw` with the host's
safe-area dimensions in points. A second layout pass expands a tall page
for crown scrolling. Blood draws the icons and controls, produces a list
of shapes and text, and handles taps with the same scene. The synthetic
fixture reconstructs the scene for each complete tap. Native input never
has authority to act for a phone.

`Canvas.swift` contains the SwiftUI drawing adapter. It translates filled
rectangles, lines, quadratic curves, arcs and text, forwards completed
taps and VoiceOver activation, and discards the question when the app
leaves the foreground. The host should create a new `WatchPreview` per
fixture, using a new view identity each time. Modes 1–4 are Ready, Help
Test Phone unlock?, Unlocked, and Code sent. The fixed fixtures use the version caption Preview.

## Checks

**The std store must be built from fork commit `cf3bd4f7`** (branch `vulti/apple-ui-0.0.25`), the compiler from `f81cf33e` or that same commit: the store of `f81cf33e` lacks `std.crypto.wipe_spare` and is refused, though both print `e480e909`.

Use the patched 0.0.25 compiler, its own std store, a local Blood checkout
at `BLOOD_SRC` containing the iOS toolkit commit `b403ece4`, and an empty
scratch directory. Run from the repository root.

```sh
work=$(mktemp -d "${TMPDIR:-/tmp}/watch-canvas.XXXXXXXX")
sh watch/apple-preview/check.sh "$work"
```

Linux exercises the Blood scene and a C consumer of its generated header.
The C test checks 220 fixed and 330 localized synthetic frames across
eleven viewport sizes and five text scales. It matches the spoken label and
button position to the painted scene, including scrolled content.
These are Blood layout checks with deterministic font metrics. Crown
scrolling, VoiceOver and actual text shaping need a watchOS run.

On Apple silicon, Xcode and the watch simulator SDK are required by
default. To check the arm64 device slice with the watchOS 26 SDK, use
a separate directory and pass the device flag.

```sh
device=$(mktemp -d "${TMPDIR:-/tmp}/watch-device.XXXXXXXX")
sh watch/apple-preview/check.sh "$device" --device
```

Each Apple check builds a Blood static library, type-checks the Canvas
adapter against its generated header and links them together as a scratch
dynamic library. The linker must resolve all symbols with ad hoc signing
disabled. The check verifies the arm64 slice, the expected watchOS platform,
the absence of a code signature and all four public Blood entry points.
The workspace keeps the load commands and symbol list in
`watch-link.commands` and `watch-link.symbols`. The check does not build
an app bundle, install it or launch it.

## Localized presentation

Use the generated header from the same build. The host supplies the same
mode, safe-area width and height, and text scale as for the fixed fixtures.

* `vulti_watch_preview_present` also takes a fresh nonzero 64-bit revision
  and two UTF-8 slices with explicit byte counts. For mode 2 pass the
  complete question and localized action name. For a status pass the title
  and version. The limits are 256 and 128 bytes respectively. Blank labels,
  ASCII controls and malformed UTF-8 fail. Allow 512 floats and 1024 bytes
  for the output. Discard any preceding frame when the call returns zero.
* Save the revision alongside the rendered frame. Replace it when the
  content, eligibility, bounds or text scale change. For a completed tap
  call `vulti_watch_preview_request` with the revision from the displayed
  frame and the current revision, the current mode and dimensions, the same
  two strings, and the position in scrolled content. The VoiceOver path
  uses the center at entries 6 and 7. An outdated frame cannot request
  confirmation. Status screens have no action.
* The check is stateless. Discard the frame on suspension and consume
  each request at most once in the host. Any paired host must separately
  verify the current invitation, foreground, wrist, lock and proximity.
  These exports do not connect to a paired session.

The Canvas adapter accepts either `WatchPreview(fixture: 2)` or the same
fixture with public labels. Use a fresh view identity for each presentation.
For example, this synthetic German question uses a revision above 32 bits.

```swift
let labels = WatchCaptions(revision: 4_294_967_297,
                           title: "Testgerät entsperren?", detail: "Bestätigen")
WatchPreview(fixture: 2, captions: labels).id(labels.revision)
```

The adapter passes the UTF-8 byte counts to Blood and reserves 1,024 bytes
for the painted text, spoken label and action. Both physical taps and
VoiceOver use the displayed frame. A changed size, text scale or caption
invalidates the old target. A rejected presentation has no visible frame
or action. A successful fixture tap returns to the fixed Ready screen.

On watchOS, compare the German question with the fixed English one. Use
the crown to reach the check at the largest text size and confirm that
VoiceOver announces the action in the supplied language. Replace the
question while scrolling and verify that a previous tap cannot advance
the replacement. Check a status with no action and a blank caption too.

## Frame contract

A call returns zero on unsupported input or inadequate buffers. Discard
both buffers in that case. Otherwise it returns up to 31 records. For the fixed
fixtures the caller supplies 512 floats and 256 bytes. The first 16 floats are a
header with content height and total used UTF-8 bytes at 0–1. The text
buffer holds the drawing runs, then the spoken label and optional action
name. Entries 2–3 give the spoken label offset and length, 4–5 give the
action name offset and length. Only the invitation has an action. Entries
6–7 give its verified center in scroll content coordinates. They are zero
on status screens. Build the adapter and library from the same revision.

The spoken label excludes the decorative checkmark. The action name comes
from the Blood model. Blood resolves the current control and checks that
its center hits that control before returning the frame. VoiceOver uses
the same Blood hit test as a tap. Each following 16-float record starts with a
type and has straight sRGB RGBA at 8–11.

* 1 is a rounded rectangle, with x, y, width, height and radius at 1–5.
* 2 and 3 are a line and quadratic curve. Start, control and end points
  are at 1–6. Width is at 7.
* 4 is an arc. Center, start and end angles in radians, and radius are
  at 1–5. Width is at 7.
* 5 is a centered text box. Bounds, point size and semibold flag are at
  1–6. UTF-8 offset and length are at 12–13.

This intentionally small format covers just the watch fixtures. It has
no persistent representation. Layout uses approximate outline metrics.
Check real font wrapping, crown input, safe areas, VoiceOver, suspension
and frame cost in an Apple simulator and on watch hardware before using
it in a paired host.

## Cloud results on December 29

At `7a67d3bc`, Linux passed five Blood tests in debug and release on
the patched compiler at `f81cf33e`. The C consumer passed 330 frame and
tap cases twice with ASan and UBSan enabled at O0 and O2. A separate
probe exercised 48 additional localized and maximum-length inputs. These
checks use synthetic labels and do not exercise native text shaping.

For the standalone static archive,
`headless.py` removes the desktop host link blocks in the **temporary
toolkit copy**. The compiler rejected those flags on the first archive
attempt. The resulting archive needed no desktop toolkit library.
The Swift adapter remains uncompiled in this Linux environment.

## ARM64 watchOS objects from Linux

With the same compiler, store and toolkit as above, use Clang and LLVM
tools (`llvm-readobj`, `llvm-nm`) on PATH. Use a private empty folder.

```sh
out=$(mktemp -d "${TMPDIR:-/tmp}/watch-arm.XXXXXXXX")
python3 watch/apple-preview/objects.py "$out"
python3 watch/apple-preview/objects.py --verify-only "$out"
device=$(mktemp -d "${TMPDIR:-/tmp}/watch-device.XXXXXXXX")
python3 watch/apple-preview/objects.py --device "$device"
python3 watch/apple-preview/objects.py --device --verify-only "$device"
```

The cross-compile requests static library IR with an empty SDK directory,
then compiles each IR file to a Mach-O object. The check inspects every
target, platform and minimum version and requires a single definition of
each exported function. Clang 19 normalizes 10.4 to 10.4.0 and warns about
overriding the target. The resulting load commands must still report
watchOS Simulator 10.4 for the default profile. The device profile uses
watchOS 26.0 on arm64 with 64-bit pointers. The pinned compiler does
not target older arm64_32 watches. Always use separate output folders.
A device check must reject a simulator directory and vice versa.

The localized presentation introduced at `7a67d3bc` produced 104 objects
each for the 10.4 simulator and the 26.0 device target. Clang 19 also
normalizes 26.0 to 26.0.0. Both sets passed the target and load command
checks, with one definition each of draw, tap, present and request.
Both failed the opposite profile's IR check as expected. Replacing one
device object with a simulator object also failed the platform check
while the IR stayed unchanged. These object checks do not cover
linking against the Apple SDK, SwiftUI rendering or pairing.

On December 30 the preview sources at `6822c5fa` passed five tests in
each of debug and release with the phone toolkit `b403ece4` on patched
0.0.25. The Linux static library passed 550 synthetic frame and hit
checks. Apple SDK linking and paired execution remain open.

On December 29 the preview at `f8345c7e` with toolkit `c1defba4`, patched
0.0.25 at `f81cf33e` and store `e480e909` produced 105 IR files. All 105
ARM64 objects and both exports passed inspection. Substituting one ARM64
iOS simulator object failed the platform check. These steps used the same
commands as the script, then ran its verification on the saved outputs.
No Apple SDK link, SwiftUI type check, device or paired runtime was involved.
