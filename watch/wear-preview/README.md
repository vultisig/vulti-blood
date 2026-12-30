# Standalone Wear OS Activity fixture

This local test host displays the five screens in `watch/view`. Its manifest
declares no permissions, disallows backup and has one unexported Activity
with no intent filters. It is separate from the paired watch app. Only
in-package test code should create the Activity.

The Activity mounts a new `BloodView` only while resumed and focused.
Losing focus, pausing, stopping or destroying the Activity removes the
view. The next view starts at Ready. No Android view state or
Blood snapshot is restored. The local test keys send one fixture byte.

| Test key | Fixture |
|---|---|
| 1 | Ready |
| 2 | Help Test Phone unlock? |
| 3 | Unlocked |
| 4 | Code sent |
| 5 | No wrist sensor |

Tapping the centered check discards the synthetic request and shows Ready.
Back or Escape also returns to Ready while a question is displayed. Its
first frame enables Back. Stale input from an earlier question cannot
dismiss or confirm a new one. A change in safe area, screen size or
title size invalidates the old button until the replacement frame is
shown. Back remains available for a displayed question with a usable
viewport. Status screens leave Back to Android.
The other screens illustrate status only. Nothing connects to a phone or
performs a live action. The lifecycle checks control presentation only.
A paired host remains responsible for every authorization decision,
including wrist presence, screen lock, eligibility and proximity.

The Wear host adapts Android size, roundness, insets and font-scale events
to the shared view in `geometry.blood`. The title and version caption each
follow Android's own text-size curve. Long captions wrap in the scroll
area. The Activity keeps focus on BloodView for rotary input. The shared
Blood view draws each status icon without an Android drawable.

## Localized presentation fixture

An in-package test host can call `presentPreview(byte[])` on the UI
thread while the Activity is resumed and focused. Each call creates a
new view. A null, empty or oversized replacement retires the old view
and displays Ready. Use synthetic public text only. The Activity accepts no
external intent payload, saves no presentation and reports no choice.
The Blood decoder also accepts the original single-byte fixture codes.

The extended record is at most 398 bytes. Integers are little-endian.

| Offset | Bytes | Value |
| --- | --- | --- |
| 0 | 1 | Format tag `0x81` |
| 1 | 1 | Screen number 1–5 from the table above |
| 2 | 8 | Fresh nonzero display revision |
| 10 | 2 | Title length in UTF-8 bytes, 1–256 |
| 12 | 2 | Detail length in UTF-8 bytes, 1–128 |
| 14 | variable | Title then detail, no terminators or trailing bytes |

On the question the detail is the centered check's accessible name.
On the four status screens it is the visible version caption. Labels
must be valid UTF-8, nonblank and free of ASCII controls. Replace the
revision when changing the displayed content. The Activity only forwards
the record to the view. Blood validates it before constructing the model.
A malformed record starts a fresh Ready display with revision zero,
without retaining a title or action from the rejected record.
Confirmation and Back discard a synthetic question locally.

## Linux checks

The reader fixture finds the localized button in the Blood accessibility
tree and sends its node key as two signed words, as BloodView does. It
checks that a press reaches the current question exactly once. Focus,
a press before presentation, a press during resizing and a node from
the previous question must all leave the question open. Confirm the
TalkBack gesture separately on a watch.

Use the matching Blood 0.0.25 compiler, std store and local toolkit clone.
The source workspace defaults to toolkit commit `70cbb1b1`. These checks
do not require an Android SDK, an APK, credentials or a device.

```sh
export BLOOD_SRC=/path/to/blood BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_JOBS=1
P=watch/wear-preview
sh "$P/tests/lifecycle.sh"
W=$(mktemp -d /workspace/wear-preview.XXXXXXXX)
sh "$P/workspace.sh" "$W"
(cd "$W" && blood check preview)
F=$(mktemp -d /workspace/wear-fixtures.XXXXXXXX)
sh "$P/tests/fixtures.sh" "$F"
sh "$F/pkg/ui/android/tests/rotary.sh"
```

The lifecycle check compiles the actual Activity with recording JVM
stand-ins for Android, the library loader and BloodView. It also checks
the manifest, copying the initial snapshot and dropping it on suspension.
The fixture check rejects invalid UTF-8, malformed records and blank
labels, then tests the public confirmation name and stale revisions on
240 and 320 dp round displays. It exercises the screen selection and
decision handler, edge and resize events, and the Android font curve
with the shared Blood model, without JNI. It also presses a decision before
a cutout or text-size change and releases it before the next frame. Only
an unchanged layout should deliver the tap. Another case starts a fresh
press on the old target after a cutout event and checks that only a tap
on the redrawn control can confirm. The suite also covers a Back press
while the check is held, then an old Back and release during
a new question. Verify the watch's system Back gesture separately on
Android 13 or newer and the legacy Back key on an older watch.

The pinned toolkit maps a crown turn to movement at the display center
followed by a vertical scroll. The Java test exercises that mapping. The
Blood fixture sends the same event sequence to a long translated question
and a status screen on 240 and 320 dp circles with a 52 dp chin. It checks
that the last line is reachable, scrolling exposes the question's check
inside the safe area and turning the crown during a press cancels the tap.
On a device, verify both directions, the speed and the final target after
releasing the crown.

The workspace stages the manifest, Java sources and
native sources. The expected native library name is `libwatch_preview.so`.
The preceding checks do not link or install the library. For an unsigned
arm64 build on Linux with Android NDK r29 and `ANDROID_NDK_HOME` set,
run the following from the repository root.

```sh
(cd "$W" && blood build preview --emit cdylib --target android-arm64 -o libwatch_preview.so)
python3 android/ui_shell/tests/native-library.py "$W/libwatch_preview.so"
```

## Unsigned SDK check

Use the workspace and library built above with `ANDROID_HOME` set to
an Android SDK containing platform 36 and Build Tools 36.0.0. Keep
`ANDROID_NDK_HOME`, `BLOOD_SRC` and the toolkit selection unchanged.
Run with a JDK that supports Java 17, Linux readelf, Python 3 and zipalign.

```sh
python3 -B watch/wear-preview/tests/package.py "$W"
```

This checks the assembled sources against the checkout, the API 28
imports, the five native view callbacks and the JNI methods of the
staged Wear toolkit. It compiles the Activity and DEX, links resources,
and verifies a temporary arm64 ZIP. The preview now explicitly targets
API 36 and loads its uncompressed library directly. The check requires
16 KiB alignment in both the ELF and the ZIP. It rejects missing reader
support, changed package contents and a linked manifest without the
expected SDK levels. It never signs, installs or retains the package.

On December 30 the preview sources at `6822c5fa` passed 13 Blood tests,
27 lifecycle checks and seven rotary checks with the phone toolkit
`70cbb1b1` on patched 0.0.25. The ARM64 library measured 1,331,984 bytes.
All 96 strong imports resolved against API 28. The four-entry unsigned
API 36 preview ZIP measured 1,397,803 bytes and passed 16 KiB alignment.

The earlier December 30 Linux run used the localized Blood sources at
`0c2d6bf8`, toolkit `8b779f47`, patched 0.0.25 and the API 36 manifest.
The ARM64 library measured 1,330,960 bytes. All 96 strong imports
resolved against API 28. The unsigned preview ZIP measured 1,396,779
bytes with four entries. This measures the standalone fixture only.
Store delivery size and the paired app are outside this test.

Actual surface recreation, hardware rotary input, ambient behavior, font
metrics, TalkBack and timing remain device checks. Paired sessions are
outside this fixture.
