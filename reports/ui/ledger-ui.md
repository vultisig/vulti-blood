# Accessibility, input, text, languages, look and store rules: what each platform's cell rests on

2026-12-31, on main at build 4440 (cff098ac8; the gate's run 53032004188 on 3bbb86e26 is green). All on Linux. Nobody has listened to a screen reader,
and no accessibility reviewer has seen any of it. "Device" is what only a person or a machine we lack can show.

## Run today on 4440

- `blood/ui_app/a11y.sh`: 0 faults on 124 screens (names, roles, where Tab goes).
- `blood/ui_app/words.py`: 1061 texts, 0 in no table, 10 languages of ours.
- `checks/i18n/run.sh`: 11 languages, 17810 texts and 1320 plural forms as in the files; 5 of 5 broken packs caught. It had been red since the app has texts of its own (`blood/i18n/own`): the script knew the translators' files alone. Mended.
- Every one of the 124 screens in all ten translations at 390, 300, 260 and 195 points wide (text at 100 to 200 % on a phone), Android's layout: nothing outside, nothing cut to no room, and one overlap, in Japanese, Korean and Chinese: the touch areas of "Edit" and "Open site" share 2.2 points, the words do not (by the tests' letters, narrower than a phone's; mended on `vulti-wip/small-reach`). At 122 points, for control, 10 of 12 parts fail.
- The extension's popup: 43 controls, all with a name; its texts in ten languages, none missing, nothing outside its 320 points. The state lines ("Approve in Vulti…", errors) are not told to a reader by themselves, as in the released one. Read from the page with nothing behind it; no popup of a running app was looked at.
- `checks/ext/keys.mjs`: Chrome 159 gives the extension its key. `checks/ext/messages`: 38 messages, 0 wrong.
- Look, by what the app hands over to be drawn (places, sizes, colours, words): of 744 views Linux has 562 and Windows 608 line for line as the Mac, but for the order of the sample rows. The others have rows or words that are the system's own. That is not a picture of a screen.
- `apple-store/check.sh`: 0 faults (the manifest of that time). `checks/notices/check.sh`: 0 missing.
- Android's `reader.sh`, `reader-app.sh`, `reader-host.sh`, `focus.sh`, `keyboard.sh`, `typing.sh`, `locales.sh`: green (4440 with `vulti-wip/one-text-size` on it).
- iPhone's `voice.sh`, `hold.sh`, `pinch.sh`, `text-size.sh`, `theme.sh`, `types.sh`, `words.sh`: green with stand-ins for Apple's headers, on Linux; `sheets.sh` is red (the shell session's).

**Found, and mended the same evening (6abd29316, `reports/production/notices.md`): no build of the iPhone took a privacy manifest in.** It is made from each finished program now. The Mac needs none: Apple asks for one on iOS and watchOS. Not seen on a Mac or an iPhone yet.

## Cells

| Platform | Accessibility | Input | Text size | Languages |
|---|---|---|---|---|
| Mac | device: VoiceOver on, first page to a copied password (`reports/handoff/mac/ui/a11y-owner.md`, C). A script on a Mac: 24 of 24 | device: a Mac with a Japanese, a Korean and a Chinese input source switched on; nothing was typed there yet | green: the app's own zoom, every screen fits; the Mac has no setting to follow | green: German and Japanese seen on a Mac, all eleven checked |
| iPhone | device: an iPhone, VoiceOver on, first page to a copied password | device: an iPhone: typing, Japanese keyboard, paste, hold, pinch | run: the simulator, iOS queue 66 | device: simulator is enough: set German and Japanese, look at the first page and at the camera's question |
| Watch | device: a watch: VoiceOver over the released SwiftUI screens | device: a watch: crown and dictation | device: a watch: largest text | green: the released app's 49 texts kept in each language |
| Android | device: a phone, TalkBack on, step 8 of `reports/production/android-app.md`. The tree is there now and is checked on 85 screens | device: a phone: other keyboards, typing by voice | green on the emulator at 200 % (the Android session, f25227e57, part of 4438); a phone still to be seen | green: `locales.sh`, all languages; the emulator |
| Wear | device: a watch, TalkBack over the released screens | device: a watch: crown, round screen | device: a watch: largest text | green: the released app's Kotlin and tables; every text its watch asks for is in all ten (read in the released sources, not started in German) |
| Windows | device: a PC, Narrator over the first page (`reports/windows/on-a-pc.md`) | device: a PC, Microsoft's Japanese and Chinese input; the keyboard alone | device: a PC at 100, 150 and 200 % | device: a PC set to German: the first page. By reading: Windows' own list of the person's languages, the pack is in the installer, and a test takes "de-DE" as that list gives it |
| Linux | device: a desktop with Orca. `a11y.py`: 25 of 25 | device: IBus or Fcitx on Wayland. Typing by script: `daily.py`, 89 of 89 on X11 and Wayland | green: the app's own zoom, every screen fits | run: `vault.py` once with LANG=de_DE |
| Extensions | device: any computer, a reader over the popup with an app behind it | green in Chrome; Firefox on Windows' runners, run 53020915688 | green: the browser's own zoom | green: ten languages, nothing missing |
| Wasm app | device: VoiceOver with Safari. A member's row says its name, state and link (seen in the page's tree, 4438); it was silent on 27 December | device: a phone's keyboard on the page; Chromium by script is green | green: `web-demo/looks.cjs` on the page of 4438, 0 texts wider than their place; the browser's zoom does the rest | green: the walk of row 219 |

**Look:** Mac: red stays (words drawn thin). Linux, Windows: device, a picture of the first page, the list, a login and Settings beside the Mac's. iPhone: device, the simulator is enough, the same four. Android: run, the same four on
the emulator beside the Mac's. Wasm: run, the same four from Chromium. Watch, Wear: they show the released app's own screens, so "as the Mac app" asks nothing of them. Extensions: the released popup in the app's colours, checked by `mac/ui-shell/extension/test.sh`.

**Store rules:** the notices are in the packages of Android, Wear, Linux, Windows, the extensions and the page, and the app names its parts (`blood/ui_app/core/components.blood`); the two Wayland protocols are named. What is left: iPhone,
a build with its manifest and notices in it, and `nm -u` of a device build on 0.0.27 must no longer name `__getdirentries64` (`reports/fork/move-0.0.27/targets.md`: gone from the code made for iOS, not looked at in an app). The extensions: every permission of ours has its reason in the released store notes (the same four, and the hosts); the data form is the owner's to confirm, at the upload. For the rest a screen reader once, as above.
The extensions in Blood are a plan: nothing to look at or to hold to a rule yet.

The ledger's lines: `reports/ui/ledger-ui.tsv`.
