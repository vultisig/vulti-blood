# Standalone Wear OS Activity fixture

This local test host displays the five screens in `watch/view`. Its manifest
declares no permissions, disallows backup and has one unexported Activity
with no intent filters. It is separate from the paired watch app. Only
in-package test code should create the Activity.

The Activity mounts a new `BloodView` only while resumed and focused.
Losing focus, pausing, stopping or destroying the Activity removes the
view. The next view starts at Ready. Each view opens with one fixed
fixture byte. No Android view state or Blood snapshot is restored.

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

## Linux checks

Use the matching Blood 0.0.25 compiler, std store and local toolkit clone.
The source workspace defaults to toolkit commit `8b779f47`. These checks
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
```

The lifecycle check compiles the actual Activity with recording JVM
stand-ins for Android, the library loader and BloodView. It also checks
the manifest. The fixture check exercises the actual screen selection and
decision handler, edge and resize events, and the Android font curve
with the shared Blood model, without JNI. It also presses a decision before
a cutout or text-size change and releases it before the next frame. Only
an unchanged layout should deliver the tap. Another case starts a fresh
press on the old target after a cutout event and checks that only a tap
on the redrawn control can confirm. The suite also covers a Back press
while the check is held, then an old Back and release during
a new question. Verify the watch's system Back gesture separately on
Android 13 or newer and the legacy Back key on an older watch.

The workspace stages the manifest, Java sources and
native sources. The expected native library name is `libwatch_preview.so`.
The preceding checks do not link or install the library. For an unsigned
arm64 build on Linux with Android NDK r29 and `ANDROID_NDK_HOME` set,
run the following from the repository root.

```sh
(cd "$W" && blood build preview --emit cdylib --target android-arm64 -o libwatch_preview.so)
python3 android/ui_shell/tests/native-library.py "$W/libwatch_preview.so"
```

The [Linux SDK and native results](../../reports/android/linux-sdk.md)
cover the earlier fixture library, Java class descriptors, DEX and resources.
With the Activity's Back callback enabled, SDK 36 AAPT2 linked the
empty resources and updated manifest into 931 bytes, up from 895.
The binary manifest retained minimum API 28, disabled backup and an
unexported Activity. The previous native and package sizes predate this
change.
Actual surface recreation, hardware rotary input, ambient behavior, font
metrics, TalkBack and timing remain device checks. Paired sessions are
outside this fixture.
