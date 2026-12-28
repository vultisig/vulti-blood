# Blood iOS: a paired test build that makes a vault without the system's owner sheet (built and installed, not driven)

DRAFT. 2026-12-27, the Mac of `setup.md`: Xcode 27.2, iOS 27.2 and watchOS 27.2 simulators. An experiment: nothing ships.
Nothing committed or pushed; no git write anywhere. Ad-hoc signatures, no team, no download, no new dependency.
No cryptographic code changed. Simulator.app was never opened (`pgrep -x Simulator`: nothing, each time I looked).
Nothing was tapped or typed: no vault, no joining, no unlock was made. Section 3 is from reading the Swift, not from a run.

## Answer

- **One function changed, in one file, for simulator builds only**: `DeviceOwnerAuthenticator.authenticate`
  (`apple/Shared/Core/DeviceKeys.swift`) returns a grant without asking the device. That is the whole source change.
- **Nothing of `scripts/shots/patch.py` is used.** It replaces the store with a temporary one in memory, the keys with new
  software keys at every start, and the setup with a canned demo (a second device played in the same process over loopback,
  sharing, auto sync and the network check switched off). None of that is the real path.
- **The pairing and the unlock run the released code**: `PhoneWatch/` (WatchConnectivity), `CosignPhone`, `CosignWatch`,
  the keychain, the vault store: byte for byte the checkout's. The watch target's Swift is unchanged (the changed file is not one of its 15).
- **Built, 0 errors; installed on the pair; both start and stay up** (same process id at 12 s and at 27 s). Both shut down again.
- Two more changes I first made and took out again because this pair does not need them: see section 1.

## 1. What changed, and what each line bypasses

The copy: `/Users/dev/Dev/Vulti/vulti-watch-pair` (`cp -Rc` of `/Users/dev/Dev/Vulti/vulti-watch`, which is untouched: `git status` there
lists the same 18 lines as before). Against the original (`watch-5/copy-against-original.patch`, whole; `watch-5/owner-check.patch`, the Swift alone):

| File | Lines | What |
|---|---|---|
| `apple/Shared/Core/DeviceKeys.swift` | +32..+38 (`#if targetEnvironment(simulator)` ... `#else`) and +52 (`#endif`) | In a simulator build `authenticate(reason:)` writes one log line and returns `AuthGrant(context: nil)`; `LAContext.evaluatePolicy(.deviceOwnerAuthentication)` is not called, so iOS shows no Face ID or passcode sheet. A device build compiles the released body unchanged. |
| `apple/project.yml`, `apple/Vulti.xcodeproj/project.pbxproj` | the watch target's `words` resource | `watch/words-watch-local.py --apply` (`watch-4.md`): the watch takes `bindings/blood/words`. |
| `bindings/blood/words/` (11 lists), `bindings/blood/words-watch.json` | new | the cut lists: 49 keys a language, 32,683 bytes. |

What the one change bypasses, by caller (all go through `auth.authenticate`): Add vault and Unlock vault (`AppModel.open`), Add your watch
outside setup, Export emergency key, Add a device, Rename vault, every locked Get / Save / Show code of `QuickTier`, sharing, and the same in the
AutoFill and Share extensions. `AuthGrant(context: nil)` is what the app's own harness passes.

**Why no key change is needed here (looked at, not assumed).** The keychain of "BloodIOS-pair-phone" (item names only, read-only) holds
`quickkey.software` and no `quickkey.enclave`, made by the unchanged app at its first start for `watch-3.md`: the released loader falls back to
its software key where an enclave key with user presence cannot be made. A software key takes a grant without a context. The identity key is the
enclave one, whose access control has no user presence (`.privateKeyUsage` only), so it never asks. The phone's screen says "software key".

**Tried and removed** (not in the copy now): forcing the software quick key in `QuickKeyLoader.load`; and skipping the watch's
`canEvaluatePolicy` ("Set a passcode"). "BloodIOS-watch" passes that check by itself: its keychain already holds `identity.enclave` and
`identity.pq` under "passcode set, this device only", made by the unchanged app, and the unchanged watch build shows "Add on your iPhone"
(`watch-5/watch-launch.png`). On another watch simulator (`watch-4.md`'s showed "Set a passcode") the watch would need that second change.

**The nearby check** is not bypassed by me: the released `PhoneWatch/DeviceRadio.swift` has its own simulator radio (no ranging, "heard" true).
So an unlock here says nothing about distance.

## 2. Build and install

```sh
python3 watch/words-watch-local.py /Users/dev/Dev/Vulti/vulti-watch-pair --apply
cd /Users/dev/Dev/Vulti/vulti-watch-pair/apple && nice -n 15 xcodebuild -project Vulti.xcodeproj -scheme VultiPhone -configuration Release \
   -destination "generic/platform=iOS Simulator" -derivedDataPath <scratch>/phone-dd ARCHS=arm64 ONLY_ACTIVE_ARCH=NO VULTI_RUST=YES CODE_SIGN_IDENTITY=- build
```

`** BUILD SUCCEEDED **`, 0 errors, 65 warnings (twice: with the three changes, then with the one; the second is what is installed).

| | |
|---|---|
| `VultiPhone.app` | `org.vulti.blood`, ad hoc, no team; program 59,243,760 bytes; 1,089 `uniffi_vulti` symbols, 0 `vb_mac_` (Rust core) |
| extensions | `org.vulti.blood.autofill`, `org.vulti.blood.share` |
| `Watch/VultiWatch.app` | `org.vulti.blood.watch`; program 3,108,848 bytes; 270 `vb_mac_` symbols as `nm` counts them, 0 `uniffi_vulti` (Blood core, the wrapper of `watch-2.md`, sha256 `c3c9a905253fa8d3`) |
| word lists in the watch app | 11 files, 32,683 bytes; `--check`: "every one of the 49 keys the watch's 15 Swift files need is shipped" |

Not as `watch-2.md`'s kept watch build in two things: `-O` as the project has it, not `-Osize`, and not stripped (one scheme build for both apps).

Install and start, headless: `simctl boot` both, pair `E533F2F9-...` "active, connected", `simctl install` phone app on the phone and the embedded
watch app on the watch (exit 0 each), `simctl launch` each once (after one `simctl terminate` for the second build). Phone process 79216 and watch
process 79205 in `launchctl list` at 12 s and again at 27 s. The phone's own log: identity check (Secure Enclave), "tailcat: server started",
"iroh: started": it reached the public relay map as decision 25 allows; nothing else was done. Pictures: `watch-5/phone-launch.png` ("software key",
Scan, Add vault), `watch-5/watch-launch.png`. Both simulators shut down with `simctl shutdown`.

## 3. What to tap for A5 (read from the Swift; not run)

Boot both, launch the watch app first and keep it on its screen (it answers nothing from the background), then the phone app.
To read the phone's log, launch with `simctl launch --stderr=<name> ...`: the file lands under the simulator's own `data/tmp/...`.
Each owner check that is skipped writes `auth: TEST COPY: owner check skipped (<reason>)`.

Make the vault (phone):
1. **Add vault**. "Choose your setup": the second row, **"This device, a watch and a QR code"** (it says "Soon" and does nothing if the phone sees no paired watch).
2. Type a made-up name in **Vault name** and **Vault name again**, then **Create vault**. No sheet now.
3. "Your QR code": **Passphrase** and **Repeat passphrase** (at least the least length the field asks for, not the vault's name), **Make code**.
4. The emergency code is on the screen. It must be read back from an image, and the simulator has no camera: take
   `simctl io <phone> screenshot q.png`, then `simctl addmedia <phone> q.png` (or **Save to Files** on the screen). Then **Check code**.
5. "Check your QR code": **Choose image**, **Photos**, pick that picture; then **Passphrase**, **Check**. The vault is saved only now ("Creating vault").

Add the watch (it follows by itself in this setup):
6. Phone shows "Answer on your watch" (or "Open Vulti on your watch": bring the watch app to the front).
7. Watch: "Help <phone> unlock?": the right round button, **Be a co-signer**. Watch: "Added", then "Ready".
8. Phone: "Make a spare key": **Not now**. "Back up your vault": **Not now**. "Add a second device": **Not now**. The list is open.
   (If the watch step fails the phone shows "Add your watch": **Try again**.)

A one-time code for the watch to help with (phone, unlocked):
9. **Add** (+), **Login**: **Site**, **Username**, **Password**; under "One-time code" **Enter setup key**, type a test key
   (the picture script uses `JBSWY3DPEHPK3PXP`), **Add**; leave "Code on one device" off; **Save**. The watch gets its piece while the vault is open.

Lock, unlock by the watch:
10. **Lock** (top left). Locked home shows "Unlock with your watch".
11. **Unlock**, type the name in **Vault name**, **Unlock**. Phone: "Asking <watch>", then "Unlocked with <watch> (Bluetooth)"; watch: "Unlocked".
    If the watch does not answer: "Your watch didn't answer".

One-time code by the watch (phone locked):
12. **Lock** again. In **Site, App or File** type the site, **Get**. The login's card: "One-time code", "Asking <watch>…", then the digits and "from <watch>"; watch: "Code sent".

Stop on the watch:
13. Watch: the **⋯** at the bottom edge ("Stop being a co-signer"), "Stop helping <phone>?", the red **Stop**. Watch goes back to "Add on your iPhone".

## What I did not do

- Nothing was driven: steps 1 to 13 are untested. In particular I did not see whether the phone simulator reports the pair to
  WatchConnectivity (`hasWatch`), whether the picture of the code reads back from a screenshot, or any time.
- The watch app is not `-Osize` and not stripped; no size here is comparable with `watch-2.md`'s ledger.
- No device build, no real watch.
- The first build (three changes) was installed and started once before the second; its only trace is that each app was started twice in all.

## Files

In this repository (untracked): this report; `reports/handoff/ios/watch-5/`: `owner-check.patch`, `copy-against-original.patch`, `phone-launch.png`, `watch-launch.png`.
Outside: `/Users/dev/Dev/Vulti/vulti-watch-pair` (new, 1.3 GB as a clone copy). `/Users/dev/Dev/Vulti/vulti-watch`: read only.
Scratch: `/private/tmp/claude-501/s/190793729218/scratchpad/watch5/` (`phone-dd/` the build, `build-phone.log`, `build-phone-2.log`).
In the two simulators' own data: `data/tmp/claude-501/s/190793729218/scratchpad/watch5/phone.err` and `watch.err` (the apps' stderr; the watch's is empty).
Simulators: "BloodIOS-pair-phone" and "BloodIOS-watch" only; both shut down, not deleted, no vault on either.

## The drive, by the main agent (2026-12-28, the simulator tool, headless)

| Step | Result |
|---|---|
| Phone sees the watch | only after both simulators were shut down and started again, the watch first, with a minute's wait; before that the watch row said "Soon" three times |
| Add vault, "This device, a watch and a QR code", name twice, Create vault | done; NO system sheet |
| "Your QR code": passphrase twice, Make code | done |
| The code read back from a picture of the screen (Photos) and its passphrase | done |
| Phone "Answer on your watch"; watch "Help ... unlock?", Be a co-signer | done; the watch (BLOOD core) shows "Ready" within about 20 s |
| Phone goes on to "Make a spare key" | reached; stopped here by the owner's word to wind up |
| A login with a one-time code, lock, unlock by the watch (three timings), the code by the watch, stop on the watch | NOT done |

So a watch on the Blood core has joined a test vault made by the released iPhone code on the Rust core. The picture of
the code is kept only in scratch and in that simulator's photo library, in no report. Both simulators are shut down;
the vault and the watch's share are still in them for the next pass.
