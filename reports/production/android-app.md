# The Android app (2026-12-30)

Branch `vulti-wip/android-production`; what is said here holds there, on main only once the gate has taken it. Toolkit: `vulti/ui-android-0.0.27` and
`vulti/ui-android-0.0.25` of vultisig/blood. Run on Linux x86-64 and on an Android 14 emulator (x86-64, software keystore). **No phone was used.**

## Mended, each with a test that was red before

| What | Shown by |
|---|---|
| The app ended itself after each AutoFill on Android 14 | `tests/once.sh`; emulator |
| A screen reader found nothing | `tests/reader.sh` 4 of 4; emulator: names, roles and places of every control of Home, Open with your key and Emergency key; what a secret field holds is not in the tree, shown or not |
| Under a chooser of Android's the open vault never locked | `tests/background.sh` 11 of 11: it locks once its idle time is over; leaving still locks at once |
| A page that comes by itself (the passphrase after a code was picked) had no keyboard: the toolkit lost the focus | toolkit tests of Android 84 of 84; emulator |
| A passphrase field was taken for the search field (every platform) | `ring_tests.blood`; shared suite 785 of 785 (before the changes of the orbit and of Back) |
| A secret field took a tap only on its line of text | `secret_target_tests.blood` |
| A picture that Android could not read was unpacked by us on the thread that draws, up to 32 million points | `picture_refused_tests.blood`; a good one of 32 million points (101 KB) on the emulator: 317 MB at most, no crash |
| A crash left Android's report with registers and memory | emulator: the app as given out 0 reports and 0 lines after SIGSEGV and SIGABRT; the debug build, to compare, 2 reports and 75 lines after SIGSEGV |
| Four threads woke some 40 times a second each while the app was locked and out of sight | a small program on Linux: 500 wakings in 10 s before, 0 after; **not yet counted on the emulator** |
| The orbit stood still where a frame takes 150 ms or more, and the app drew without end | `orbit_slow_tests.blood`; emulator: 54 frames and going before, 18 and then none after; it also turns when the app comes back to the front |
| Of every list and file page a screen reader was told the + alone | `tests/reader-app.sh`: all 85 screens against what a Mac's reader is told, 6 of 6 |
| Android's Back did nothing in Get, and left the app from the pages of Home's vault picker | `get_back_tests.blood`, `tests/back.sh` 15 of 15 |
| Check scripts had fallen behind the sources | they run |

## The packaging

The release session's: `android.md` beside this. The manifest here has the released app's backup rules, right-to-left, own names for AutoFill, passkeys and the
share sheet, no claim of `otpauth:` and no verified link (decision 73).

## Blood 0.0.27

The app checks and builds for arm64: 13,886,584 bytes stripped (0.0.25: 13,989,240). The scripts of `tests/` and Wear's were run on it, 50 runs; the five that were red were mended and run again
alone. Not run on an emulator with 0.0.27: the compiler has no x86-64 Android target there yet.

## Not done, or not shown

- Pairing, backup and emergency kit with the released app, both ways: begun. 26.9 was built from its tag (debug and `profile`) and runs beside ours on the
  emulator with the network cut; no vault has moved yet. Two Blood devices joining on Android 14.
- Typing by voice or a switch into a field (`SET_TEXT`), and TalkBack itself (the emulator has none).
- Features: most rows of `reports/ledger.md` still say part.
- The look beside the Mac app, by pictures.

## What needs a real arm64 phone (Android 12 or later; 14 for passkeys), with a test vault

A test build that can be debugged. Between installing and the first start: `adb shell run-as <id> sh -c 'mkdir -p no_backup; touch no_backup/local-only'`, or the app asks
the public relays (step 6 on mobile data needs them: the owner's word first).

1. **Keystore.** Make a vault; Settings must not say "software key". Restart the phone; Get with the fingerprint. Remove the screen lock; the app must say that the quick key is gone and make another after a lock is set again.
2. **Fingerprint and face.** Get, cancel once, fail three times, then the phone's PIN.
3. **AutoFill** in Chrome (set as a third-party service) and in one app: fill, save, a second login, a code; the app must stay open.
4. **Passkeys** at webauthn.io: make one, sign in, sign in while the vault is locked.
5. **Camera.** Scan a code of another device at arm's length and in dim light; take a photo for a login; refuse the camera, then allow it in Settings.
6. **Two phones.** Pair on one Wi-Fi; sync; one on mobile data.
7. **Leaving.** Open the vault, press Home: locked on return. Open the photo chooser and wait 16 minutes: locked on return. The list of recent apps shows no content.
8. **TalkBack.** On; open the vault without looking; the passphrase is said as dots.
9. **Speed.** Cold start, opening 1,000 logins, scrolling them; frames by `adb shell dumpsys gfxinfo <id>`; the battery after a night with the app in the background.
10. **Update.** Install a build with a higher number over it; the vault opens.
