# Android host checks on Linux

The host checks at app commit `bb473657` used Android toolkit `4e5b53af`, Blood 0.0.25 from `f81cf33e`, std store `e480e909` and OpenJDK 21.0.13. These are component checks with synthetic input. No signing, installation, vault or device was involved.

## Hardware keys and the expanded symbol set

At `dcceb580`, SDK 36 and D8 checked both Java hosts with the Android
toolkit at `8b779f47`. The 45 form cases passed, and the nine JNI
registrations and six static callbacks matched the compiled classes.
AAPT2 linked all 145 phone symbols. All 28 additions since
`0e39b8ee` and two earlier symbols passed individual compiled XML
path checks.

| Host | Minimum API | Unsigned DEX bytes | Default resources and manifest bytes |
| --- | --- | --- | --- |
| Phone | 31 | 223,000 | 101,711 |
| Standalone Wear preview | 28 | 102,528 | 931 |

`python3 android/ui_shell/tests/catalogs.py` passed with one, four
and eleven synthetic languages. Resources and manifest measured
101,711, 102,164 and 102,240 bytes respectively. These figures exclude
the separate text assets and native library. This run produced no APK.

At `b4c9f0f8` the focused Android preview suite passed 15 cases on
patched Blood 0.0.25. The test routed hardware arrow events through
the toolkit into a synthetic PDF preview. It covered pending and failed
pages, a stale page identifier, zoom, focus and overlay restrictions.
All eight Back and visibility cases passed, alongside the API 31, 33
and 34 callback recordings. A JVM recording of BloodView mapped both
directional keys and left the focused editor in control.

Pass the assembled Android workspace to both checks.

```sh
sh android/ui_shell/tests/preview.sh "$ws"
sh android/ui_shell/tests/back.sh "$ws"
```

On device, verify the keyboard,
IME, modal overlays and a synthetic multipage PDF. A physical Wear
device is still needed for Back, rotary input and spoken labels.

## Deferred keyboard and touch feedback

With the visibility checks in Phone.java and Android toolkit
`8b779f47`, SDK 36 produced a 222,700-byte phone DEX, up 216 bytes.
English and German resources with the manifest stayed at 84,743 bytes.
Wear preview sizes stayed at 102,528 and 895 bytes. All 45 form checks,
nine JNI registrations and six callback descriptors passed. The
132-entry synthetic ZIP passed 16 KiB alignment and content checks
with a 3,176-byte test library.

Both the keyboard and feedback recordings reproduced a stale request
after stop and resume on the same Activity before the fix. After it,
`tests/keyboard.sh` passed a repeated field tap and twelve stale or
unnecessary requests. `tests/feedback.sh` passed two Blood tests and
60 callbacks. `tests/awake.sh` passed two Blood tests and its window
recording. Physical keyboard, IME and vibration checks remain open.

## Android default-network callback

At `94efe4e6`, SDK 36 produced a 222,484-byte phone DEX, up 740 bytes
from the screen-on check below. The linked English and German resources
and manifest were 84,743 bytes. The Wear preview remained at 102,528
and 895 bytes. All 45 form checks, nine JNI registrations and six
callback descriptors passed. The synthetic 132-entry ZIP again passed
the contents and 16 KiB alignment checks with a 3,176-byte JNI stub.

`sh android/ui_shell/tests/changes.sh [scratch-parent]` passed two
Blood tests and a Java recording. The active callback delivered all
301 simulated updates. The recording also covered a failed registration,
a failed unregister, descriptor reuse, repeated shutdown and 24 races
between a pending write and close. The host releases the subscription
after a failed open or after the last reader finishes. No network was
used. A real Wi-Fi to cellular handoff, callback counts after restarts
and pairing across devices remain unverified.

## Screen-on lifetime and camera callbacks

At `79cc8821`, SDK 36 produced a 221,744-byte phone DEX, up 156 bytes
from the feedback check below. The English and German resource table
with its manifest stayed at 84,743 bytes. Wear remained at 102,528
and 895 bytes. The 45 form cases, nine JNI registrations and six
callback descriptors passed. The synthetic 132-entry ZIP passed both
the content and 16 KiB alignment checks. It used a 3,176-byte JNI
test stub, so these figures do not measure the complete app.

`sh android/ui_shell/tests/awake.sh [scratch-parent]` passed two Blood
tests and a recording Java host. They check the OS request bytes,
failed display requests, hidden and detached windows, rotation,
stop and resume, delayed requests after Activity replacement and
invalid input. `sh android/ui_shell/tests/launch.sh` passed both
orders of startup and view attachment. Confirm on a device that
a visible setup screen reacquires the window flag on resume and
that an idle list can time out.

The Android card and ID camera actions in `fb848f68` reuse the
existing Camera2 binding. [Camera and device checks](ui-plan.md)
describe their synthetic coverage. For image gestures,
`sh android/ui_shell/tests/preview.sh "$W" [scratch-parent]` passed
14 tests at `c48a554f`. The headless gallery fixture uses both
Android and iOS layouts. Check the real native gestures on each OS,
including taps beside the image, page changes and interruptions.

## Phone feedback and updated Android symbols

The SDK 36 rerun included Android toolkit `8b779f47`, the drawable
changes in `1c12ff68` and haptic dispatch in `1baedfce`. The earlier
measurements below predate these changes. The 45 form checks, nine
JNI registrations and six callback descriptors passed. The unsigned
132-entry ZIP passed content and 16 KiB alignment checks. This used
a synthetic JNI stub and test translations, so it gives no full
download size or device performance estimate.

| Fixture | DEX, bytes | Linked resources and manifest, bytes |
| --- | ---: | ---: |
| Phone with English and German | 221,588 | 84,743 |
| Wear preview | 102,528 | 895 |

`python3 android/ui_shell/tests/catalogs.py` linked and verified
84,322, 84,779 and 84,851 bytes for one, four and eleven supported
languages respectively.

`sh android/ui_shell/tests/feedback.sh` passed two Blood tests and
50 synthetic host checks. The recordings cover disabled and inactive
states, malformed requests and loss of focus before dispatch. Actual
haptic effects, OEM mappings and the system preference still need a phone.

## App language selection on Android 13 and later

When language tables are supplied, `android/ui_shell/locales.py` stages
the existing Blood pack and an Android language list for AAPT2. English
remains the fallback. A translated choice must have entries in a supplied
table and a language code supported by Blood. English-only builds keep
the original manifest. No extra on-device code or permissions are required.

Run `android/ui_shell/tests/locales.sh "$W"` with an assembled phone
workspace. The JVM recorded Main's initial state and BloodView's fallback
when a restore had no saved data. The phone exports an empty snapshot.
Patched Blood 0.0.25 then read the synthetic assets through the same
language selector and decoder as startup. All 16 cases passed across 11
tables, including a switch back to English and a Traditional Chinese
preference followed by a supported second choice.

With SDK 36, `python3 android/ui_shell/tests/catalogs.py` linked and
inspected three synthetic sets. AAPT2 showed the expected language names.
An empty translation and an unsupported language stayed out of the list.
Removing the manifest reference failed the multilingual check. The test
compared each pack byte for byte with the existing Blood packer.

| Supported languages | Linked resources and manifest, bytes |
| ---: | ---: |
| 1 | 82,929 |
| 4 | 83,382 |
| 11 | 83,454 |

The unsigned SDK fixture used English and German with the same staging
step. It linked 83,346 bytes of resources and manifest and a 221,272-byte
phone DEX. All 45 form checks, nine JNI registrations and six callback
descriptors passed. The synthetic 130-entry ZIP passed the 16 KiB alignment
and content checks. Its native library was a test stub.

On an Android 13+ device, still check App languages in system settings,
change the app language with the phone app open, restart it, then restore
the system default. Check both the phone and the AutoFill sheet, including
the transition back to English. Check system language fallback on Android
12. No device, installation or signing was used for these checks.

## Android notification prompt dispatch

After the phone prompt began checking the current Activity and pending
job, the SDK 36 check with toolkit `8b779f47` produced a 221,272-byte
phone DEX, up 224 bytes from the keyboard build. Manifest and resources
stayed at 82,929 bytes. Wear stayed at 102,528 and 895 bytes. The same
45 form cases and nine registrations plus six callback descriptors passed.
No new native library, package or installation was required for this check.

Run `android/ui_shell/tests/notify.sh` on a JDK. All 22 synthetic cases
passed. The prior host failed the assertion that the call stays pending
until the UI thread dispatches the request. The launch and camera lifecycle
checks also passed. Actual Android notification delivery and system
permission dialogs still need device verification.

## Keyboard navigation on Android toolkit `8b779f47`

The Android View and NativeActivity now forward keyboard Home, End,
Page Up and Page Down to the existing Blood handlers. Both recording
tests failed against the old host and passed after the mapping change.
The Java test checked the focused editor and system Home. The C23 test
covered key down, repeat, release and system keys in its existing mock
host. The constants match SDK 36, NDK r29 and Blood's host ABI.

On Linux, the SDK check passed 45 form cases, nine JNI registrations
and six callback descriptors. NDK r29 compiled six API 31 phone objects
and five API 28 preview objects for arm64. Both DEX files grew by
64 bytes when staged with this toolkit. The resource sizes stayed
unchanged. The earlier linked library and ZIP measurements below
remain specific to their recorded revisions.

| Host staged with `8b779f47` | Unsigned DEX bytes | Manifest and resources bytes |
| --- | ---: | ---: |
| Phone | 221,048 | 82,929 |
| Wear preview | 102,528 | 895 |

Hardware keyboard navigation and native editor focus on device
remain unverified.

## Wear status icons in Blood

With Android toolkit `76356bef`, patched Blood 0.0.25 (`f81cf33e`, store
`e480e909`) and Build Tools 36.0.0, the SDK check at `626879f3` used
the updated Wear preview host. The standalone preview now draws status
icons in Blood. AAPT2 compiled an empty resource directory and linked
only the manifest and resource table. The phone retains its shield icon.

| Host | Minimum API | Unsigned DEX bytes | Linked resources and manifest bytes |
| --- | ---: | ---: | ---: |
| Android | 31 | 220,984 | 82,929 |
| Wear preview | 28 | 102,464 | 895 |

All 45 form cases passed and the nine JNI registrations and six static
callback descriptors matched. The phone packaging fixture used synthetic
text and a JNI stand-in. Its 129 entries passed the 16 KiB alignment
check. No APK was signed, installed or kept.

The older Wear preview resource counts below include the standalone
drawable. The linked archive is now 1,118 bytes smaller than the former
2,013-byte archive. These component sizes do not measure a download.

### ARM64 Wear preview with status icons

On December 29 the standalone preview linked with NDK r29 using
`blood build preview --emit cdylib --target android-arm64`. Its twelve
Blood inputs matched the layout, view and preview sources at `7eacb566`
apart from the later `pub` on `status_icon` for web reuse. The function
body was identical. No second binary was built for that visibility change.

| Library measurement | Earlier synthetic preview | Updated synthetic preview |
| --- | ---: | ---: |
| `libwatch_preview.so` bytes | 1,318,584 | 1,323,640 |
| Raw deflate level 9 bytes | 690,532 | 693,111 |

The independent `native-library.py` check verified all three LOAD segments
at 16 KiB alignment and all 96 strong imports against the API 28 stubs,
including 59 versioned imports. The direct libraries were Android's
`libandroid`, `libc`, `libdl`, `liblog` and `libm`. The dynamic symbols
included `JNI_OnLoad` and Blood's Android open, event, close, snapshot and
reader exports. The resource archive from this assembly was byte-identical
to the 895-byte SDK result above. The native build ended at the shared
library. A later size check assembled a private unsigned ZIP from those
same inputs. No APK was signed or installed.

### Matching Wear package size check

The December 29 follow-up rechecked all twelve Blood source hashes and
rebuilt the Android host with SDK 36 and D8 for API 28. AAPT2 linked the
same manifest and empty drawable set. The resource archive matched the
one from the native build byte for byte.

| Synthetic fixture | Earlier preview at `b08ffc0e` | Updated preview |
| --- | ---: | ---: |
| Unsigned ZIP bytes | 1,384,489 | 1,389,459 |
| Whole ZIP raw DEFLATE level 9 bytes | 743,937 | 746,174 |

The updated ZIP contains the linked manifest and resources (895 bytes
before assembly), classes.dex (102,464 bytes compressed to 51,884), the
uncompressed ARM64 library (1,323,640 bytes) and 13,040 additional bytes
of headers and padding. The local verifier checked every entry against
its inputs and validated CRCs. SDK `zipalign -c -P 16 -v 4` passed with
resources.arsc at byte 708 and the library at byte 65,536. The private
checkpoint retains `size.log`, `size.exit`, `MANIFEST.sha256` and the
fixture with SHA-256
`e399ca143e0b83a853eb26b51be12192bcceed2268e8ad1b0439fffce00ce6dd`.

These figures estimate the synthetic presentation only. Actual download
size, paired operation, rendering and lifecycle checks on hardware remain
unverified.

## Camera owner checks at 8e782ad2

The camera fixture rejected a replacement Activity before the shutter
request and before image delivery. SDK 36 passed all 45 form cases,
nine JNI registrations and six callback descriptors. The phone DEX is
220,984 bytes, with 82,929 bytes of resources and manifest. Wear preview
sizes did not change. The 129-entry unsigned synthetic package passed
the SDK alignment check again. No camera or phone was attached.

An isolated copy of the assembled phone workspace with a synthetic
stand-in passed the application input checks. A missing Android entry,
an entry differing from its source and a stale library were rejected.

## Camera2 host at 2d963c63

SDK 36 compiled the Android camera binding. All 45 form checks, nine JNI
registrations and six callback descriptors passed. The phone DEX is
220,852 bytes and its linked resources and manifest are 82,929 bytes.
The separate Wear preview has a 102,464 byte DEX and 2,013 bytes of
linked resources. These measurements exclude Blood native code and
translations.

The temporary synthetic package passed the 16 KiB check with 129
entries and an NDK arm64 API 31 stub. Rejection checks covered five
environment overrides, an unsupported ABI, a library from a different
workspace and an extra library supplied in fixture mode. A matching
application library still needs to be built and tested with this gate.

The Camera2 fixture exercised a photo-only session, a single shutter
press, duplicates, timeout, replacement, hidden views and disconnection.
The fixture supplied synthetic pixels. Camera permissions, shutter
timing, rotation, low light and captures during Activity transitions
still require devices. Keep the Java and Blood hosts together.

## Indexed PDF host at 4e3115de

SDK 36 compiled both Java hosts with deprecation warnings. All 45 form
cases passed. Nine JNI registrations and six static callbacks matched
the compiled descriptors. The toolkit was `76356bef`.

| Host | Minimum API | Unsigned DEX bytes | Linked resources and manifest bytes |
| --- | ---: | ---: | ---: |
| Phone | 31 | 216,072 | 82,929 |
| Wear preview | 28 | 102,464 | 2,013 |

The PDF request now carries a page index. Its reply includes a page
count alongside the dimensions and ARGB pixels. Keep both sides at a
matching version. These sizes exclude the native library, language
assets and signing.

The JVM fixture passed ten PDF lifecycle and page-selection cases,
three pixel transfers and six image encodes. Eleven Blood reply tests
passed. At `f8b5c267`, the preview suite passed ten tests, including
a Blood scene that enlarged a synthetic 200 by 100 image to 400 by
200 within a stationary frame. Device checks still include rendering
a multi-page PDF, pinch and rotation, memory pressure and lock during
a page turn.

## Keyboard and Back checks at bdf39732

The phone and Wear Java sources compiled against Android 36 with deprecation warnings. The SDK checks passed 45 form cases and verified nine native registrations and six static callbacks. The Android workspace included all 131 shared test files unchanged and six native host C sources.

| Host | Minimum API | Unsigned DEX bytes | Linked resources and manifest bytes |
| --- | ---: | ---: | ---: |
| Phone | 31 | 215,764 | 82,929 |
| Wear preview | 28 | 102,464 | 2,013 |

Three Blood tests exercised the Android Back policy, nested Settings, menu and scanner precedence, active search and keyboard insets. Twelve focused Blood tests covered idle policy and field interactions, including another tap on a focused plain field after keyboard dismissal. JVM callbacks exercised the API 31, 33 and 34 Back paths and recorded a single keyboard request on a repeat tap. The tests detected removal of the keyboard's first refusal on Back and removal of the stale view check. Test physical and gesture Back, keyboard animation and the same field on a device.

These component sizes omit the native library, localization and signing. The native phone result below came from an earlier snapshot. Do not mix these Java classes with that library.

## Phone and Wear host update at d92b3177

The phone host uses toolkit `76356bef`. The SDK check compiled against Android 36, passed 45 form cases, verified nine native registrations and six static callbacks and ran D8 and AAPT2. The final phone D8 run reused the compiled classes, recompiling the changed Activity and phone bridge with the same SDK. The figures below exclude the Blood native library, localization assets and signing.

| Host | Minimum API | Unsigned DEX bytes | Linked resources and manifest bytes |
| --- | ---: | ---: | ---: |
| Phone | 31 | 215,256 | 82,929 |
| Wear preview | 28 | 102,464 | 2,013 |

The phone now requires matching native and Java revisions for the camera preview, pixel transfers and sheet callbacks. A new Java host must not be paired with an older library.

The synthetic tests covered the following cases on Linux.

* The camera checks passed 64 orientation combinations and 10 Blood cases for frame ownership, placement and image replies. Verify rotation and scrolling on a phone and a tablet.
* Android discovery handled loss, replacement, failure, timeout, duplicates and stop on both callback APIs. An earlier host replayed a stale resolution in the same test. Real device discovery and reconnection remain unverified.
* Six Blood wake tests and the recording JVM handler covered form replacement and late timers, work and replies. Removing the ticket check made the JVM test fail. The app link cache also survived simulated JNI buffer wipes and replacement. Exercise two consecutive forms in an Android app.
* The chooser passed 13 lifecycle cases, two independent tickets and 14 photo paths. A copy without the fallback failed. Verify with an Android device lacking the system photo picker and a slow document provider.

## Earlier toolkit 76356bef update

The Android workspace assembled from app commit `9e65633a` without
patch rejects. The source checks found six device C units, all 130 shared
test files unchanged and one copy of each camera handle. These checks
inspect inputs only.

The SDK check ran again with the phone and Wear inputs from that commit. Java compilation against Android 36 passed with deprecation
warnings. All 45 form cases passed. The nine native registrations and
six static callbacks matched. D8 and AAPT2 produced these unsigned
components with the new reader action and Android drawable set.

| Host | Minimum API | DEX bytes | Resources and manifest bytes |
| --- | ---: | ---: | ---: |
| Phone | 31 | 210,568 | 82,929 |
| Wear preview | 28 | 102,464 | 2,013 |

On Linux, the current host tests passed 6 PDF cases, 3 raw pixel
transfers and 6 image encodes. The Blood reply decoder passed 6 tests
with synthetic input including straight-alpha ARGB rows and the older
RGBA format. Rebuild the Java and Blood parts together. Older native
libraries cannot consume the new ARGB replies. The focused Android
reader test passed on the toolkit. TalkBack behavior on hardware and
phone reader eligibility remain open.

These counts exclude native libraries, words and signing. The earlier
native measurements below use the toolkit and fixture versions shown
there.

## Earlier SDK checks

All 17 Java host sources (12 phone, four shared toolkit, one Wear fixture) compiled with Java 17 source and target settings against Android platform 36 revision 2. The compiler reported deprecated API use. The JVM form test returned 45 good and zero bad. The test classes are kept out of the DEX inputs. The JNI check uses the compiled Java descriptors for the nine native methods registered at startup and six static callbacks. A negative test changing the first argument of the phone bridge from int to long failed as expected. This check cannot exercise ART or the JNI calling convention.

| Host | D8 minimum API | Unsigned DEX bytes | Linked resources and manifest bytes |
| --- | ---: | ---: | ---: |
| Phone | 31 | 209,556 | 80,954 |
| Wear preview | 28 | 102,228 | 2,013 |

D8 and AAPT2 used Build Tools 36.0.0. The resource column measures the archive from the resource linker. Do not treat the sum as a download size. These checks omit the native Blood library, word packs, signing and final packaging. The Wear fixture has no paired-device session.

The native source check compiled six arm64 phone objects at API 31 and five Wear objects at API 28 twice, with Clang 19.1.7 and the NDK’s Clang 21.0.0. Both used Android NDK r29 C headers. The phone adds its JNI bridge to the five shared host sources. A relocatable object check cannot prove that the full application links or starts. Check both the phone and the watch on actual hardware, including the watch ABI and renderer support.

## Repeat

Use Python 3, a JDK with the compiler and javap modules, an Android SDK containing platform 36 and Build Tools 36.0.0, and the NDK. The two application workspace directories must be empty beforehand. Set `BLOOD_SRC` and `BLOOD_STD_STORE` as in the phone README, and `ANDROID_HOME` and `ANDROID_NDK_HOME` for the local Android tools. Leave emulator overrides unset.

```sh
sh android/ui_shell/workspace.sh "$PHONE"
sh watch/wear-preview/workspace.sh "$WEAR"
sh android/ui_shell/tests/sdk.sh "$PHONE"
sh android/ui_shell/tests/native-host.sh "$PHONE" "$WEAR"
```

The SDK test uses the phone workspace's toolkit Java sources for both hosts, which matched the Wear preview toolkit in this run. The native test defaults to the NDK's Clang. Set `ANDROID_CLANG` to an absolute compiler path to check another version with the same NDK headers.

## Temporary unsigned package check

The development script `apk.sh` creates a signed debug build. Keep it
out of these checks. Use the SDK's `zipalign` from Build Tools 36.0.0 or
set `ZIPALIGN` to its absolute path. The fixture compiles a synthetic JNI
library with the NDK and makes two tiny language tables. Both check
modes discard the temporary ZIP without signing or installing it.

```sh
sh android/ui_shell/tests/sdk.sh "$PHONE" "$SCRATCH" --unsigned-fixture
```

For a matching application library built directly in the workspace as
below, supply the same revision's approved translations explicitly.

```sh
sh android/ui_shell/tests/sdk.sh "$PHONE" "$SCRATCH" --unsigned "$PHONE/libapp.so" "$WORDS"
```

The application check refuses a library outside the workspace, an
older modification time than its staged inputs, a mismatched Android
host or toolkit, and debug or emulator overrides. These checks catch
common build mix-ups. They cannot prove the origin of a library copied
into the workspace. Use a clean assembly and build the library there.
The checks verify the API levels, native dependencies, alignment of ELF
segments and stored native bytes, manifest flags and archive contents.
The synthetic result gives no application download estimate.

## Native library checks

Build the two arm64 libraries from the assembled workspaces. Use absolute paths for the workspaces and leave emulator overrides unset. No APK or signing is required.

```sh
(cd "$PHONE" && blood build app --emit cdylib --target android-arm64 -o libapp.so)
(cd "$WEAR" && blood build preview --emit cdylib --target android-arm64 -o libwatch_preview.so)
python3 android/ui_shell/tests/native-library.py "$PHONE/libapp.so"
python3 android/ui_shell/tests/native-library.py "$WEAR/libwatch_preview.so"
```

The check needs GNU readelf and the Linux x86-64 NDK sysroot. It inspects ELF architecture, load segments for 16 KiB pages, the JNI entry and direct dependencies. It compares strong imports with the NDK platform stubs at API 31 for the phone or API 28 for the Wear fixture. A versioned reference must resolve against the named system library and version. Runtime loading of Vulkan, ZIP alignment, renderer behavior and actual device compatibility need separate checks. The raw DEFLATE figure describes only the library. The test packaging script stores the native library without compression.

For the phone, the checker requires the JNI entry, the four Blood view
callbacks and `vulti_phone_call`. Wear uses the same four view callbacks
plus its screen reader. Each must be a defined, globally exported function.
An optional weak reference to the reader on the phone does not publish
a TalkBack tree. Run `python3 android/ui_shell/tests/native-callbacks.py`
with the Linux NDK to check each omission and reject weak and data
substitutes. This checks the symbol table only. Calling conventions and
runtime dispatch still need a device test.

On Android 14 and later both phone activities mark the Blood host, editor
and surface as sensitive before the initial snapshot. The Android 0.0.25
toolkit carries the setting into the root, virtual nodes and their events.
Run the recording checks with an absolute path to the assembled workspace.

```sh
sh android/ui_shell/tests/reader-host.sh "$SCRATCH" "$PHONE"
```

These exercise call order, both sensitivity settings and API 31 through 36.
On older versions the setter is unavailable. The phone still publishes no
virtual reader tree. Before enabling it, verify declared-tool access on device,
including virtual nodes and events, and keep hidden fields out of the projection.

Two synthetic NDK JNI fixtures at API 28 and 31 passed this ELF check. It rejected four separate invalid samples with a missing JNI entry, wrong architecture, 4 KiB load alignment or extra direct library. The patched Blood compiler linked a separate synthetic arm64 test library. Its target list rejected `android-armv7` before compilation, so this pin does not cover 32-bit Wear devices.

### Unsigned phone package with Android Files navigation

On December 30, Linux built the phone from `a627a5b0` with the Files
keyboard changes and Android toolkit `70cbb1b1`. Across 914 staged files,
only the Android README and the pin test differed from `a9883e66`.
Checksums of the assembled sources matched before and after compilation.
The build used patched Blood 0.0.25 at `f81cf33e`, store `e480e909`, NDK
r29 and SDK 36. The package test used synthetic English and German
Sample tables. Subsequent app changes require a fresh build.

| Check | Result |
| --- | --- |
| ARM64 library | 14,056,312 bytes |
| Raw DEFLATE level 9, library alone | 7,745,137 bytes |
| ELF load alignment | 16 KiB on all three segments |
| Strong imports resolved against API 31 | 157, including 120 versioned |
| Phone DEX | 223,728 bytes |
| Phone resources and manifest | 102,132 bytes |
| Temporary unsigned ZIP | 160 entries, 16 KiB alignment passed |

The Java host passed 45 form cases. Nine JNI registrations and six
static callbacks matched the classes. All 145 Android symbol names and
compiled paths passed. The five direct imports were libandroid, libc,
libdl, liblog and libm. This check cannot rule out statically linked
code. The app reader symbol remained weak and undefined, so these
results do not establish TalkBack support. The Wear host check produced
a 103,248-byte DEX and 983 bytes of resources and manifest.

The temporary ZIP was discarded. These component sizes exclude store
processing. No signing, installation or device execution was involved.

### Unsigned phone package at b9377ed2

The December 30 Linux build paired the app at `b9377ed2` with Android
toolkit `e988eb06`, patched Blood 0.0.25 at `f81cf33e`, store `e480e909`
and NDK r29. The source checksums matched before and after compilation.
The SDK 36 unsigned check used that workspace's own library plus the
synthetic English and German Sample tables from its fixture. Include
`blood/i18n/pack.py` from the same revision when staging a partial checkout.

| Check | Result |
| --- | --- |
| AArch64 library | 14,035,640 bytes |
| Library alone with raw DEFLATE level 9 | 7,730,928 bytes |
| ELF load alignment | 16 KiB on all three segments |
| Strong imports found at API 31 | 157, including 120 versioned |
| Native bindings | 9 JNI registrations and 6 static callbacks |
| Phone DEX | 223,148 bytes |
| Linked resources and manifest | 102,132 bytes |
| Temporary unsigned archive | 160 entries, 16 KiB alignment passed |

The library directly imports only Android's libandroid, libc, libdl, liblog
and libm. All 45 form checks and 145 symbol checks passed. The test discarded
the archive. These figures exclude the full translation catalog and do not
measure a store download. Later keyboard and calendar changes need another
build. Installation, runtime loading, rendering and accessibility on a
phone remain unverified.

### Phone arm64 result at bf22d1c9

Patched Blood 0.0.25 from `f81cf33e`, store `e480e909`, Android toolkit `4e5b53af` and NDK r29 built the full phone workspace with `blood build app --emit cdylib --target android-arm64`. This measures the earlier phone revision before the newer camera and AutoFill callbacks. No device, signing or installation was involved.

| Measurement | Result |
| --- | --- |
| Stripped AArch64 `libapp.so` | 13,784,888 bytes |
| Raw DEFLATE at level 9, library only | 7,581,159 bytes |
| LOAD segments | Three, each aligned to 16 KiB |
| Exports checked | `JNI_OnLoad`, `blood_android_open`, `blood_android_close`, `blood_android_event`, `blood_android_snapshot`, `vulti_phone_call` |
| Direct libraries | `libandroid.so`, `libc.so`, `libdl.so`, `liblog.so`, `libm.so` |
| Strong imports | 157, including 120 with explicit versions |
| Matching phone DEX | 206,752 bytes |
| Matching linked resources and manifest | 80,954 bytes |

The phone manifest requires API 31. The library carries an Android 28 ELF note. Checks against both API 31 and API 28 found all strong imports, including their required versions and providers. The lower ELF note does not lower the app’s minimum API. The linker consumed 338 LLVM bitcode objects, six host C objects and Android toolchain startup and runtime inputs. Vulkan is loaded at runtime. These results establish linking and static checks only. Startup, device compatibility and actual transfer size remain unverified.

### Wear preview arm64 result

Blood 0.0.25 built the five-screen Wear presentation at `b08ffc0e` as a stripped Android API 28 shared library with NDK r29. The bytes below cover only the synthetic presentation and Android host. The fixture has no session, pairing or live authorization. No APK was installed.

| Measurement | Result |
| --- | --- |
| `libwatch_preview.so` | 1,318,584 bytes |
| Raw deflate at level 9 | 690,532 bytes |
| LOAD segments | Three, each aligned to 16 KiB |
| Exports checked | `JNI_OnLoad` and `blood_android_` open, close, event, snapshot and reader |
| Direct libraries | `libandroid.so`, `libc.so`, `libdl.so`, `liblog.so`, `libm.so` |
| Strong imports | All 96 imports present in API 28 stubs, including 59 versioned references |

The Linux check rejected three altered readelf samples with a wrong library, wrong version and unknown version index. The toolkit also opens the system Vulkan library at runtime. Device support for that renderer still requires a physical watch. The native check is separate from the DEX and resource counts above. These measurements do not establish the size or performance of the paired app.

## Tool downloads

Fetched from [Google’s Android SDK repository](https://dl.google.com/android/repository/) on 2026-12-29. Archive checksums matched the corresponding entries in Google’s repository index. Only selected SDK and NDK components were extracted. None of the tools is an application dependency.

| File | Version | SHA-256 |
| --- | --- | --- |
| `repository2-3.xml` | Google repository index snapshot | `352f67bfc17d846b95cd794866e6d13ee234ea20a2f4b37370471b78794f5665` |
| `platform-36_r02.zip` | API 36 revision 2 | `37607369a28c5b640b3a7998868d45898ebcb777565a0e85f9acf36f29631d2e` |
| `build-tools_r36_linux.zip` | 36.0.0 | `5d9ac77fb6ff43d9da518a337b4fcf8f9097113df531d99ccefe80ef7ce8250b` |
| `android-ndk-r29-linux.zip` | 29.0.14206865 | `4abbbcdc842f3d4879206e9695d52709603e52dd68d3c1fff04b3b5e7a308ecf` |
