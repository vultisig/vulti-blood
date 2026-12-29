# Standalone watchOS presentation fixture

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
Test Phone unlock?, Unlocked, and Code sent. The watch version is the
literal word Preview.

## Checks

Use the patched 0.0.25 compiler, its own std store, a local Blood checkout
at `BLOOD_SRC` containing the iOS toolkit commit `c1defba4`, and an empty
scratch directory. Run from the repository root.

```sh
work=$(mktemp -d "${TMPDIR:-/tmp}/watch-canvas.XXXXXXXX")
sh watch/apple-preview/check.sh "$work"
```

Linux exercises the Blood scene and a C consumer of its generated header.
The C test checks 220 fixed and 110 localized synthetic frames across
eleven viewport sizes and five text scales. It matches the spoken label and
button position to the painted scene, including scrolled content.
These are Blood layout checks with deterministic font metrics. Crown
scrolling, VoiceOver and actual text shaping need a watchOS run.

On Apple silicon the script additionally
needs Xcode and its watch simulator SDK. It builds an unsigned static
library and type-checks the Canvas adapter. It never signs or installs an
app.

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
  These exports do not connect to a paired session. The included SwiftUI
  simulator adapter still uses the fixed fixtures.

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
its center hits that control before returning the frame. VoiceOver still
goes through the tap export. Each following 16-float record starts with a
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

Linux passed all three Blood tests in both debug and release on the
patched compiler at `f81cf33e`. For the standalone static archive,
`headless.py` removes the desktop host link blocks in the **temporary
toolkit copy**. The compiler rejected those flags on the first archive
attempt. The C consumer of the resulting header and library verified
four synthetic frames and their hit tests. It needed no desktop toolkit
library. The Swift adapter is uncompiled here. The Mac check targets
the compiler's watchOS 10.4 arm64 simulator profile.

## ARM64 simulator objects from Linux

With the same compiler, store and toolkit as above, use Clang and LLVM
tools (`llvm-readobj`, `llvm-nm`) on PATH. Use a private empty folder.

```sh
out=$(mktemp -d "${TMPDIR:-/tmp}/watch-arm.XXXXXXXX")
python3 watch/apple-preview/objects.py "$out"
python3 watch/apple-preview/objects.py --verify-only "$out"
```

The cross-compile requests static library IR with an empty SDK directory,
then compiles each IR file to a Mach-O object. The check inspects every
target, platform and minimum version and requires a single definition of
each exported function. Clang 19 normalizes 10.4 to 10.4.0 and warns about
overriding the target. The resulting load commands must still report
watchOS Simulator 10.4.

On December 29 the preview at `f8345c7e` with toolkit `c1defba4`, patched
0.0.25 at `f81cf33e` and store `e480e909` produced 105 IR files. All 105
ARM64 objects and both exports passed inspection. Substituting one ARM64
iOS simulator object failed the platform check. These steps used the same
commands as the script, then ran its verification on the saved outputs.
No Apple SDK link, SwiftUI type check, device or paired runtime was involved.
