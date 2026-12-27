# Blood's screens on Android: what is there, what is missing

2026-12-27. The owner: "skip kotlin-shim, go straight to blood UI + blood core on android". So: the screens of `blood/ui_app` as they are, drawn by the toolkit, calling the Blood core directly, in `android/ui_shell`. No UniFFI, no Kotlin core. An EXPERIMENT for test vaults; nothing ships, no cryptographer has read the ports, nothing has run on a phone.

## Shown by building, not by reading

- **All of `blood/ui_app` builds for `android-arm64` unchanged**: screens, core, network, tailcat, in one library of 10.6 MB stripped (`-O` as Blood builds by default, not yet made small). Only `main.blood`, the desktop's window loop, has another in its place (`android/ui_shell/entry.blood`, some 200 lines).
- For comparison, today's app has 33.2 MB of native libraries (`size-arm64.md`) and its Kotlin besides. Not the same thing yet: AutoFill, the camera and text reading are not in this one.
- **Seen on the emulator, from a fresh install** (27 December): the first-run help, home, the choice of a setup, a vault's name and a passphrase typed on Android's keyboard into secret fields, shown and hidden by the eye, Back, and the emergency code made by the core. The vault was not finished there yet: the picture key comes next.
- The library opens the app, takes a size and steps frames on arm64 with Android 12's C library under qemu, without a trap.

## What the toolkit has for Android (upstream's, the same in `vulti/ui-all`)

`BloodView`: a `SurfaceView` with a render thread; Vulkan 1.1 renderer; touch, fling as Android's own, pinch; bars, cutout and keyboard insets frame by frame; predictive Back; TalkBack; text sizes; high refresh rates; fonts from the APK; reduced motion. Upstream's `dev` has nothing more for Android today; two of its branches (`fix/ui-android-*`) mend a spin and a rejected keyboard.

## What was missing and is written (branch `vulti/ui-android`, not pushed yet)

| | |
|---|---|
| `blood_ui_field_offsets` | the one function without which a secret field does not link. Answers 0, as on Linux: the toolkit then lays the text out itself |
| **Typing into Blood's own fields** | upstream lays Android's `EditText` over a field, which keeps the password as a Java `String` that nobody can wipe. Now the View itself is what the keyboard writes to: each piece goes on as it comes, nothing is kept in Java. A secret field says "password, learn nothing" |
| `Surface.send_with` | a message from outside the tree: jobs, the clock, the size |
| `View.within` | the room that bars and keyboard leave, for a screen that asks for the window's size |
| Symbols | upstream draws Apple's symbol names as a letter or a dot. Now a name is looked up among the app's drawables; the shapes are those of today's app (`symbols.py`), 91 of them |
| A revealed secret | was asterisks. Now it is put into the frame's text for one present and wiped, as in the toolkit's desktop window |
| `setInitialSnapshot` | where the app's files are and its language, before the first frame |

## What is missing still

| | Where | Note |
|---|---|---|
| Keys in Android's keystore, biometrics | app | today a STAND-IN: software keys in a file. `Keys` of `blood/ui_app/core/device.blood` is the place. Needs Java for `KeyStore`, `KeyAgreement`, `BiometricPrompt`. **Blood's identity key is P-256, which the keystore can hold; what the released app does stays as it is** |
| Pictures drawn from bytes (the picture key, photos) | app | the toolkit has the call; the entry does not make it yet |
| Jobs on threads of their own | app | today they run on the render thread: a slow unlock stops the picture |
| Clipboard, marked secret, cleared after 60 s | both | today the app's own scrap |
| Other devices: local network, tailcat | app | the code is in the library; needs multicast and Android's network callbacks |
| Files, photos, camera, links, share sheet, reminder | app | cases of `app.host.Host` |
| Locking when the phone sleeps | app | `Notices` |
| **A revealed secret keeps its letters in the renderer's caches** | toolkit | the text atlas and the table of widths keep each character that was shown, not their order. `UI_RUN_SECRET` is honoured on the Mac, not on Android. Before any real vault |
| Bytes of a keystroke in JNI | toolkit | the array of one keystroke is not wiped |
| Phone layout | screens | they already follow a width down to 340 points; the look is the Mac app's. Parity with the Kotlin app (decision 39): not compared yet |
| AutoFill, credentials, the watch, widgets | app | services that Android starts by itself, without this View. They need the core through another door |

## Faults found on the way

- Blood's `std` asks the running kernel, not the target, how `struct stat` is laid out. On an x86-64 emulator that translates arm64 every file then reads as no file. A phone is not affected. Told to the fork's session; `uname.c` stands in.

## How it is run here

There is no phone and no hardware virtualisation, so: Android 12's x86-64 emulator in software, which translates the arm64 library. Its CPU lacks one instruction the drawing needs; `emulator/f16.py` puts whole-number code in its place in the test copy alone (all 2^32 values compared with the CPU's: 0 wrong). It shows whether it works and how it looks. **It says nothing about speed or smoothness (decision 40): that needs a phone**, as do biometrics, the keystore's hardware, the camera, other keyboards, and TalkBack by ear.
