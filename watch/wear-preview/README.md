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

Both decision buttons discard the synthetic request and show Ready. The
other screens illustrate status only. Nothing connects to a phone or
performs a live action. The lifecycle checks control presentation only.
A paired host remains responsible for every authorization decision,
including wrist presence, screen lock, eligibility and proximity.

The Wear host adapts Android size, roundness, insets and font-scale events
to the shared view in `geometry.blood`. The Activity keeps focus on BloodView
for rotary input. The preview workspace stages the Android shield drawable.

## Linux checks

Use the matching Blood 0.0.25 compiler, std store and local toolkit clone.
The source workspace defaults to toolkit commit `4e5b53af`. These checks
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
an unchanged layout should deliver the tap.

The workspace stages the manifest, Java sources, Vulti shield drawable and
native sources. The expected native library name is `libwatch_preview.so`.
No Android linking or installation is performed. SDK and NDK compatibility,
surface recreation, hardware rotary input, ambient behavior, actual font
metrics, TalkBack and timing remain device checks.
