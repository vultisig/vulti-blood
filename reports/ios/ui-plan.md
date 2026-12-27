# Blood's app on iOS: what is there, what is missing, in which order

2026-12-27, for decision 58. The screens of `blood/ui_app` as they are, on the toolkit, over the Blood core, in `ios/ui_shell`; only the necessary Swift. An EXPERIMENT for test vaults: nothing ships, no cryptographer has read the ports. **Nothing here has run on an iPhone or in a simulator.** COMPILED: done here, on Linux. READ: from the sources.

## Answer

- **The whole app compiles for the iPhone and for the simulator today, with no change**: screens, core, network, tailcat (COMPILED to `arm64-apple-ios17.4` with `--emit ir`, 278 pieces, 0 errors, some 50 s; the same with the Mac's services of `blood/ui_shell` in it). Not linked: that needs Xcode's SDK.
- **The core needs no port.** Two things to settle, below: one private system call in Blood's `std`, and that Blood cannot tell iOS from macOS.
- **The toolkit's iOS part is a start, not a host for this app.** It draws, scrolls and speaks to VoiceOver, but it keeps the typed text in a `UITextField` (a password as a string that nobody can wipe), has no fling, no pictures, no clipboard, no multi-line typing.
- **One necessary Swift file**, the same as on the Mac: `mac/ui-shell/keys/DeviceKeys.swift` (decision 36). The host is Objective-C, as the toolkit's is.

## What the toolkit has for iOS (READ)

`pkg/ui/ios`: `BloodViewController.m` (one view, some 500 lines) and `surface.blood`. `vulti/ui-all` at `e78a75b4` and upstream 0.0.25 have the same but for a few lines on roles; 0.0.25 brings nothing more for iOS.

There: a `CAMetalLayer` with the Mac's own renderer; touch, tap and drag; tap to focus and blur; the field in focus scrolled above the keyboard; VoiceOver labels, values, traits, press and scroll; reduced motion; system symbols; saving a snapshot; it stops when the app leaves the front.

| Missing | Where | How |
|---|---|---|
| **Typing without a `UITextField`** | toolkit | the view itself is `UITextInput`, as Android's view is the keyboard's editor. Secret: `secureTextEntry`, so iOS's own keyboard, no prediction, no other keyboard; each key goes on as it comes; the view answers with dots and a length, never the text. Not secret: marked text (Japanese, Korean, Chinese), selection, dictation |
| Lines, notes | the same | today's host takes one-line fields alone |
| Paste, Copy, Select All over a selection | the same | `UIEditMenuInteraction`. A revealed password may be copied by hand (decision 43) |
| Password AutoFill **into** our own fields | the same | off for the vault's own passphrase: checked against the released app's fields |
| Fling, rubber band, tap stops the scroll | toolkit | UIKit's own numbers, from a hidden `UIScrollView` whose offset is read, so that it feels as every other app |
| Swipe from the left edge goes back | toolkit | `EV_BACK` as on Android |
| 120 Hz | toolkit, `Info.plist` | the display link's preferred range; `CADisableMinimumFrameDurationOnPhone` |
| Bars, Dynamic Island, home indicator, keyboard frame by frame | toolkit | the layer fills the screen and the app gets the insets (`View.within`), as on Android. Today the view stops at the safe area |
| Pictures from bytes; `blood_ui_field_offsets`; clipboard, marked secret and gone after 60 s | toolkit | 33 functions of the desktop window have no body on iOS. The pictures' and offsets' are the renderer's own; clipboard is `UIPasteboard`, `localOnly` with an expiry; the window's others answer 0 |
| Shaders ready at start | toolkit | iOS compiles them from source at each start; the Mac has them built in (`shaders.metallib`). The same for iOS, one for the simulator |
| Text sizes, Bold Text, dark mode while open | toolkit | events to the app |
| A native view inside a screen (the camera's picture) | toolkit | `surface_attach`, as on the Mac |
| Haptics | app | the released app's four (`Haptics.swift`) and the two of its buttons |
| Glass of iOS 27 | later | a bonus (decision 40) |

Good news by reading: a revealed secret is safer here than on Android. iOS uses the Mac's renderer, which keeps no secret letter in its caches (`UI_RUN_SECRET`), and strings made for Core Text are wiped. The rest of `vulti/ui-android` that iOS needs is shared code already: `Surface.send_with`, `View.within`, a revealed secret in the frame's text for one present.

All of it goes to a new branch **`vulti/ui-ios`** of `vultisig/blood`, from `vulti/ui-android` (`abf9c61f`), with an upstream wish for each in `reports/fork/upstream-issues-ui/` (`ios-1` typing, `ios-2` scrolling and back, `ios-3` insets, `ios-4` pictures, clipboard and offsets, `ios-5` shaders, `ios-6` the two of the next section).

## What the compiler and the core need

| | |
|---|---|
| Compiler | the fork's `vulti/all-0.0.23`, as everywhere. Its iOS archives have never been made or run |
| **`__getdirentries64`** | Blood's `std` lists folders with it. On iOS it is a private function: it works, but App Review refuses programs that name it. No matter for tests; before any store. Asked of the fork's session: `readdir` on iOS |
| **`@target(os: "macos")` means every Apple system** | so one source cannot say "not on iOS". Our packages are chosen by the workspace script instead, as for Android. A wish upstream: `os: "ios"` |
| `os_sync_wait_on_address` | from iOS 17.4, which is our floor (decision 30) |
| Not on iOS, and used by the Mac's services alone | `SecCode*`, `SecRequirement*`, `IO*Power*`, `proc_pidinfo`: their files stay out |
| HTTPS beside the relay (the Help page, the breach check) | on iOS there is no list of roots (decision 29), so Blood's own `http` cannot judge these servers. The released app asks `URLSession`; `ui_shell.fetch` does too and stays. **`TlsRoots` must be asked by nothing on iOS** |

## The app's side: `blood/ui_shell`, file by file

- **As they are** (the same frameworks on iOS; to be shown in the simulator): `cf`, `keychain`, `auth` (Face ID by the same calls), `enclave`, `jobs`, `wait`, `bell`, `picture`, `words`, `settings`, `times`, `reminder`, `fetch`, `listed`, `notice`, `ui_keys`.
- **Another file of the same name in `ios/ui_shell`**: `show` (share sheet, Quick Look, Photos picker), `panel` and `kept` (Files), `camera` (its view; reading the code is the same), `open` (links, Settings), `lock_on` (background, not sleep), `app` (one copy runs, always).
- **Left out**: `door`, `peer`, `asker`, `account_door`, `shared`, `login_item`, `extension` (browser), `iphone`. The released iPhone app has none of what they serve: browser extension, SSH agent, agent tools, other accounts, login item.
- **New**: photos from the camera; Join Wi-Fi (`NEHotspotConfiguration`); `otpauth:` links, files and codes that open the app; the screen kept awake while a code shows; the network's changes; Apple's judge for the relay.

### Safety, as the released app does it

- **Lock** when the app goes to the background, unless a pair, share or sync is under way, which gets the some 30 s iOS allows (`VultiPhoneApp.swift`). `bye` goes out first.
- **The app switcher's picture**: a plain window over everything from `didEnterBackground`; sheets too.
- **Keys**: same calls, access classes and names as the experiment's Mac app. Bundle `org.vulti.blood.screens`, app group and keychain group `org.vulti.blood.screens.shared` (`own_name.blood`, unchanged), team `243DQ8379V`. In the simulator there is no Secure Enclave: software keys, as the released Swift falls back.
- **The relay** (decision 29): `libtailcat.Trust` answered by `SecTrustEvaluateWithError` with the SSL policy for the relay's host, no pin, no exception, no when in doubt. All else of TLS stays in Blood.
- `Info.plist`: portrait only; `_vultiblood._tcp` and `_vbuitest._tcp` in `NSBonjourServices`; the reasons for Face ID, camera, photos and local network in the released app's words, 11 languages.

### Differences the screens must know

`blood/ui_app` was written as the Mac app, and the released Swift asks `isMac` in 11 places and `#if os(iOS)` in 75: rows for the browser extension and agents, "this Mac" in words, "drop it here", Take Photo first, number keys. No look is changed by this session: what is content goes to the coordinating session as patches, one switch `App.mac`, after the first screen is seen.

## Order

1. **First screen in the simulator**: `ios/ui_shell` with a test folder and software keys, as Android's first. The toolkit's host with insets, offsets, pictures.
2. **Typing**: the view as the keyboard's editor. Then unlock and list.
3. **The real shell**: keychain, Face ID, lock, shield, jobs on threads, clipboard.
4. Scrolling, back, 120 Hz, shaders; then measured on the iPhone against the released app: start, unlock, scroll at 10,000 logins (decision 40).
5. Camera, photos, files, share, links, reminder, Wi-Fi.
6. Bonjour, the local-network question, tailcat, the relay's judge.
7. Extensions (AutoFill, share), with the session that builds them; the watch is another session's.

Shown here on Linux each time: the compile for both targets, the names that must not be in the program (`nm` of the IR against a list), the shared code's tests, the phone's sizes (375 by 667 to 440 by 956) drawn by `blood/ui_app`'s own pictures. **What only a Mac can tell: that Objective-C compiles, that it links, and everything a person sees.**

## For the Mac agent (text for `reports/handoff/ios/QUEUE.md`)

**A. Now, before there is a host: does it link at all?** Simulator SDK only, nothing signed, nothing launched. `BLOOD` is the first agent's built compiler of `vulti/all-0.0.23` (use it, change nothing there); `BLOOD_SRC` a clone of your own of `vultisig/blood` at `a350b25c`.

```sh
cd vulti-blood-ios && git pull; export PATH=<folder of BLOOD>:$PATH BLOOD_SRC=<your clone>
(cd $BLOOD_SRC && env -u BLOOD_STD_STORE blood build --std-store /tmp/vb-ios/std)     # the folder must not be there before
export BLOOD_STD_STORE=/tmp/vb-ios/std
VB_FOR=linux sh blood/ui_app/workspace.sh /tmp/vb-ios/w && cd /tmp/vb-ios/w           # with the stand-ins, not the Mac's services
for t in ios-sim-arm64 ios-arm64; do time blood build app.main --target $t --emit staticlib -o /tmp/vb-ios/$t.a; done
nm -u /tmp/vb-ios/ios-sim-arm64.a | sort -u > /tmp/vb-ios/undefined.txt
cd pkg/ui && for f in mac/metal_mac.m; do xcrun -sdk iphonesimulator clang -target arm64-apple-ios17.4-simulator -std=c23 -fobjc-arc -fsyntax-only -Imac -I. $f; done
```

Report: the two sizes and times, `undefined.txt`, every error whole. Whether the archive holds objects of `shell_mac.m` (AppKit): then the toolkit's package needs a part for iOS.

**B. When `ios/ui_shell` is on main**: `ios/ui_shell/build.sh sim` makes the app without an Xcode project (`blood` to an archive, `clang` for the host, `swiftc` for the key file, a bundle), then `xcrun simctl install` and `launch` on a simulator of your own, and screenshots with `simctl io`.

**C. The owner's iPhone** needs profiles: a small Xcode project around the same script, `-allowProvisioningUpdates`, which registers `org.vulti.blood.screens`, its group and later its extensions on team `243DQ8379V`. **Not before the owner's yes in the queue.** First on the iPhone: Face ID, the Secure Enclave, the camera, 120 Hz, the local network.

## For the owner, when it comes to it

- C above: new identifiers on your personal team, and an app "Vulti Blood Screens" beside the released one on your iPhone.
- The simulator has iOS 27.2 alone. Our floor, 17.4, is tested by nobody until an older simulator is downloaded or an old phone is found.
