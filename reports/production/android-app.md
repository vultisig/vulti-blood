# The Android app (2026-12-30)

Branch `vulti-wip/android-production`; what is said here holds there, on main only once the gate has taken it. Toolkit: `vulti/ui-android-0.0.27` and
`vulti/ui-android-0.0.25` of vultisig/blood. The second list and the walk hold at cb3dd28c3 of the branch, with toolkit `vulti/ui-0.0.27`. Run on Linux x86-64 and on an Android 14 emulator (x86-64, software keystore). **No phone was used.**

## Mended

Each has a test. It was red before the mend, but for the crash and the screen reader, where the emulator showed the fault.

| What | Shown by |
|---|---|
| The app ended itself after each AutoFill on Android 14 | `tests/once.sh`; emulator |
| A screen reader found nothing | `tests/reader.sh` 4 of 4; emulator: names, roles and places of every control of Home, Open with your key and Emergency key; what a secret field holds is not in the tree, shown or not |
| Under a chooser of Android's the open vault never locked | `tests/background.sh` 12 of 12: it locks once its idle time is over; leaving still locks at once |
| A page that comes by itself (the passphrase after a code was picked) had no keyboard: the toolkit lost the focus | toolkit tests of Android 84 of 84; emulator |
| A passphrase field was taken for the search field (every platform) | `ring_tests.blood`; shared suite 785 of 785 (before the changes of the orbit and of Back) |
| A secret field took a tap only on its line of text | `secret_target_tests.blood` |
| A picture that Android could not read was unpacked by us on the thread that draws, up to 32 million points | `picture_refused_tests.blood`; a good one of 32 million points (101 KB) on the emulator: 317 MB at most, no crash |
| A crash left Android's report with registers and memory | emulator: the app as given out 0 reports and 0 lines after SIGSEGV and SIGABRT; the debug build, to compare, 2 reports and 75 lines after SIGSEGV |
| Four threads woke some 40 times a second each while the app was locked and out of sight | a small program on Linux: 500 wakings in 10 s before, 0 after; emulator: the four threads 40 a second before, 0 after, the app's processor time 8% before, 2.7% after |
| The orbit stood still where a frame takes 150 ms or more, and the app drew without end | `orbit_slow_tests.blood`; emulator: 54 frames and going before, 18 and then none after; it also turns when the app comes back to the front, a quarter turn of the inner ring. The owner's Pixel showed no orbit in the build before this; not yet seen there with it |
| Of every list and file page a screen reader was told the + alone | `tests/reader-app.sh`: all 85 screens against what a Mac's reader is told, 6 of 6 |
| Android's Back did nothing in Get, and left the app from the pages of Home's vault picker | `get_back_tests.blood`, `tests/back.sh` 15 of 15 |
| Check scripts had fallen behind the sources | they run |

Later the same day:

| What | Shown by |
|---|---|
| All images of the window shared 16 MiB, and three copies of it: the second large photo of an item "could not be opened" | toolkit: `vulkan_android_test` part `images`; app: `pictures_tests.blood` 8 of 8. Now 64 MiB at most, one copy; what is released is wiped; a phone keeps the photos beside the one that is looked at |
| "Save image" of the released app was missing beside "Save to Files" | `images_tests.blood`; emulator: the code's image is in Pictures |
| The page of the picture key began at the top, not in the middle | the same test; emulator |
| Over a vault whose quick key is gone another one was made, and no name found the vault | `tests/keys.sh` 6 of 6 (a keystore made up on the JDK) |
| An update that finds neither vault nor keys looked like a new phone | the app's own test (`own_keys_tests.blood`); emulator: an updated copy without a vault starts as before |
| The search for other devices was asked ten times a second whether it had news | `tests/nearby.sh` on API 31 and 34; emulator: the road's thread woke 9.6 times a second at rest, now 0.11 |
| With a code on the screen and no relay to ask, the road's thread came round every millisecond (every platform) | `checks/net/road/road.py`, part `idle`; emulator: 81.5 a second before, 0.21 after |
| **A tap on Home's "Site, App or File" ended the app once a vault was there** | `tests/typing.sh`; emulator |
| iroh was not in the Android app | it is, its key sealed as tailcat's (`tests/network.sh` 14 of 14); two Linux apps joined by it (below) |

In the night to 31 December, each with a test that was red before:

| What | Shown by |
|---|---|
| **Past 15 seconds after the person's check a phone's key answers no more, and five steps asked it later than that**: a restore onto three devices, Replace device with the emergency key, Rename vault with other devices, a new key, joining by a backup. Each ended in an error. Four read the vault again by the slots that the run holds, the fifth asks the person once more | `restore_tests`, `adding_tests`, `renaming_tests`, `alone_screens_tests`, with a check that runs out; emulator: the restore |
| A vault that opened after a quarter of an hour without a touch locked at once, and a setup under way ended | `jobs_tests.blood`; emulator |
| 14 of 200 code images that Save image itself makes were not read, and the person waited for a search in a picture | `tests/code-images.sh`: all read now |
| Paste over a held field went away at once, and reached no secret field | `tests/paste-offer.sh`; emulator |
| Get's store began anew where the key's 15 seconds were too few for all the sites | `quick_sites_tests.blood`, `tests/keystore.sh`; made in turns now, with a count |
| Another quick key under an open vault: Get found nothing | `quick_sites_tests.blood` |

## The packaging

The release session's: `android.md` beside this. The manifest here has the released app's backup rules, right-to-left, own names for AutoFill, passkeys and the
share sheet, and no verified link (decision 73). From 1064ab275 on the app is offered for `otpauth:` links beside other apps, as 26.9 is (decision 90): on the
emulator Android asked which app, and the link opened "Add code to" after the unlock. From b4bd24b96 on the screens can be pictured and recorded (`release/capture`).

The package for people was made once by `release/build.sh android` with the pinned tools: org.vulti.blood 26.46 (4421), unsigned, APK 13,870,917 bytes
(SHA-256 `5dbfecd3…f699`), bundle 8,010,618 bytes (`88ee2b69…8c19`); the check looks for 52 needles and finds none. It is installed nowhere.

## Blood 0.0.27

The one compiler, built here by the fork's recipe, has the announced hash (`eb60a19b…f538f`). The app is built with it for arm64 and x86-64, and the x86-64 one runs
on the emulator. All scripts of `tests/` and Wear's: 58 of 58 on 59d503dc3. The shared suite on 4bf65a06d: 849 of 850 in time; the one, a restore that finds real keys in pictures, had lost
its longer limit by a mistake of mine, has it again, and passed when run alone (5 min 28 s) on the merged tree 8098d674f.

## A vault from its first screen on, on the emulator (30 December, 18:15 to 19:14 UTC)

Our app, x86-64, Blood 0.0.27, and two of our Linux apps. Tailcat and the local network were off and iroh had one relay, the real iroh-relay 1.7.0 on this machine; that
address was the only change to the program. Seen on the screens of both sides:

1. The phone made a vault for three devices; both Linux apps scanned its code and joined.
2. A login was added on the phone. Lock. Unlock: one Linux app scanned the code; "Linked to PC C (relay)"; the login arrived there.
3. The app was ended and started. Get from Home, with the phone's PIN, showed the login.
4. Unlocked once more, a login made on the Linux app arrived on the phone.
5. Locked, AutoFill in another app's form: the row, the PIN, the login chosen, the warning that the site could not be reached to check the app, "Fill anyway": both
   fields were filled.

## A backup of released 26.9, on the emulator (31 December)

Made by the engine built from the tag 26.9: a vault with 70 entries and 11 files, its code and its picture key; test data. On the phone: Import backup, three devices, the
code image, passphrase and name, the picture; then two of our Linux apps joined. Each of the two had 70 entries. Their values were not compared here. The key was found in the
picture in 11 to 13 minutes, without hardware help for the emulator; a phone's time is not known.

A backup that the phone saved was read by one of the Linux apps, which lacked one login and 7 files: "1 items added. 7 files restored."

Not in either walk: a direct path of iroh (the emulator is in airplane mode), a public relay, a fingerprint, a real browser.

## Passkeys, on the emulator (Android 14, 31 December, 04:19 to 05:13 UTC)

Tree 8098d674f, x86-64. The caller was a small test app in a browser's name, signed with a test key; the test build alone trusted that key. No site answered: the answers were
checked here with another library (P-256 by Python's `cryptography`).

1. Vault locked, "Create passkey for webauthn.io?" in Android's own sheet, the PIN: made. The Inbox said "1 pending"; after the next unlock the entry stood in the vault.
2. Two sign-ins by the PIN: both signatures good under the key given at the making; challenge, origin, site's hash and user right.
   Android's sheet covers the app, and leaving the app locks it: on a phone a sign-in is always one to a locked vault.
3. Nothing offered to: another site, `notwebauthn.io`, `http://`, a request for another key's id, an app that is no known browser (sign-in and making). Offered to
   `login.webauthn.io`, as the rules of passkeys allow.
4. The same key asked for twice: "Already saved in Vulti". A no at the PIN: the page is told that the person cancelled.
5. The entry deleted: no longer offered.

Android waits 3 seconds for the list, from the page's request on. Cold, from a process that Android had ended, on this emulator without hardware help:

| build | from the request to the answer |
|---|---|
| an app that answers at once with nothing (what Android itself takes) | 1.60 to 1.98 s, 7 runs |
| ours, as for people | 1.59 to 2.15 s, 6 runs |
| ours, one that can be debugged | later than 3 s, 2 of 2 |

Between Android's call and the answer ours takes about 0.15 s (106 to 306 ms, 10 runs): the browser's certificate, the library, the list. No screen, no network and no quick store
is opened for it. Loading the library while Android still binds the service was tried and gained nothing. A phone's own time is not known.
When the 3 seconds pass, Android shows no sheet and tells the page "No credentials available", the same as for none; the service is not asked again and cannot change it. The process
runs by then, and the next try is answered in about half a second. At a trial with a build that can be debugged, open the app first.

## 31 December, afternoon: first run, IPv6, the sheet, the gate

On branches until the landing named takes them; all on the emulator (x86-64, Android 14), nothing on a phone.

| What | Shown by | Goes in |
|---|---|---|
| The first run has rows for AutoFill (Android 14: "asks", and passkeys with it), green on the system's own yes alone | `first_run_tests.blood` 9 of 9; emulator: both settings turned on from it. **The AutoFill row stays grey there**: this image's own call for passkeys throws, also with both on | 4433 |
| The phone's IPv6 addresses are in what it tells the others: C reads `getifaddrs`, `libtailcat.listed_ends` hands it to the shared choice | libtailcat 7 of 7; emulator: IPv4, link-local and two test addresses with their masks. **No real IPv6 or mobile network** | 4433 |
| AutoFill's and the share sheet have the app's own rows, search and buttons | emulator, light and dark: search, a login picked, "Fill anyway" still asked, a site with a login, one without. Cold start, 8 each on a slow machine: mean 5.0 s before, 5.1 s after, spread 1.5 to 1.8 s | 4436 |
| A button that wraps its words had no ground: on the Docs page without a network white words on almost white | `settings_text_tests.blood`, red before; seen on the sheet, the Docs page itself not looked at | 4435 |
| A changed shared screen could break Android's checks unseen | `android/ui_shell/tests/shared.sh`, in the gate by `others.sh`: 23 checks, found by what they read | 4436 |
| "None found" stood beside "Too many tries", though nothing had been looked for | emulator, before; not seen again after | 4436 |

## 31 December, evening, to 1 January: text size, a press, the clipboard, the same bytes

On the emulator (x86-64, Android 14) unless said; **nothing on a phone**.

| What | Shown by | Where it stands |
|---|---|---|
| Android's text size grows the whole app, also while it is open; the sheets keep their own curve | `tests/text-whole.sh`; list, login, edit form, Settings, menus, Docs, scan page with the camera's picture at 100 and 200 %; a menu, a held finger, a form and a Paste offer open while it changes: nothing fires | in 4439; the one-size follow-up `vulti-wip/one-text-size` looked at |
| The caret lay over a value's last letter in a form | `narrow_tests.blood`, red before; seen at 100 and 200 % | in 4439 |
| A press was lost when the keyboard slid away while the finger was down | the kernel's own touch events on the unlock page's eye: 0 of 6 taken in 4443, 6 of 6 with the mend, 3 of 3 with the keyboard still; `tests/motion.sh` | `vulti-wip/android-taps` |
| A copied password stayed on the clipboard when Android froze or ended the app | Android 14, the app: frozen gone after 103 to 111 s, ended after 112 s, before the mend still there. A small app with the same class on Android 12, 14 and 16: at home, ended, ended with the screen dark. A force stop leaves it until the next start | toolkit `vulti/ui-android-clip`, read by secure; waits for the new pin |
| The release build is the same bytes from two clones | 4443, main 2375bfc61: the worktree here and a fresh clone from GitHub in another folder, each with an empty cache; `cmp` of the APK (`9268b926…`) and of the bundle (`6fd293d3…`) finds nothing. One machine, one day | shown |
| Android and Wear scripts | none red: 59 on 4435, 61 on 4439, on 4443 and on `android-taps`; 61 on 4445 | |

## 1 January: the core's cases on android-arm64

The core library for android-arm64 (main 8e79fa732, Blood 0.0.27, `mac/blood-ffi/build.sh --target android-arm64`, 339 functions, 14,165,186 bytes) against the Rust's answers.

| What | Count |
|---|---|
| Parts of `mac/differential`, all but `threads`; seeds 1 and 2, scale 1 | 24 x 2 |
| Cases, and arguments damaged on purpose among them | 3,560,884; 706,095 |
| Wrong; traps | 0; 0 |
| Broken copies of the same library (the first edit of `codes`, `folders`, `hold`, `slots`, `log`, `passkeys`), each built and run the same way | 6 of 6 caught |

The program is `mac/blood-ffi/test.c`, linked with Android's own C library (NDK 29, API 31), and the processor is qemu's. **It is not a phone**: no time, no processor of a real make, no
dynamic loading. `threads` was left out because its program is another one.

## Not done, or not shown

- A Lock right after a save, on the slow emulator, said "Could not save the vault" though nothing was lost. Lock now ends its cut round evenly; seen without the message on the emulator. A
  phone's own time is not known.
- A vault that opens by its picture, made on the phone, to its end. Hiding the key takes 74 s of processor time on this machine and more than an hour in the emulator, which has no hardware help
  here. Two tries ended while it hid the key: the second in the emulator's own Vulkan library, the first left no trace.
- With the released app: a backup of the phone's restored in 26.9, which needs a key exported on the phone; pairing, both ways. Two Blood devices joining over the local
  network on Android 14.
- A vault whose decoy shows retired logins asks for the check once more after an unlock that took longer than 15 seconds.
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
