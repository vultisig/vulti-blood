# Review: Android, Wear, the toolkit's Android branch

30 December 2026. Read and run at main c513f7a1, against the state of 28 December (7ce496e4). Compiler: the fork's 0.0.25 (f81cf33e) with `android-x64` picked onto it. Seen on an Android 14 emulator in software, x86-64, with a test vault made by the app of 28 December. Nothing ran on a phone.

Mends, not on main: branch `vulti-wip/review-android` (b4151754, d212c2f6). Each has a test that is red without it.

**Since then:** main has the mends of 1 and 2 (1ab135e0), and disks that lack a function are refused now (cb07527c). **It has not the mend of 3** (d212c2f6: one line and its test), and the Android pin is the branch's tip now, which still lacks the two functions of 4. Nothing below was run again on the newer main.

## Findings, the worst first

| | | Where | How it was seen |
|---|---|---|---|
| 1 | **On Android nothing can be saved.** Every save, and the round after each unlock, says "Error: not written"; the switch that was pressed stays on. Since cd545c3b a save needs `checked_read` and `checked_remove`, whose defaults answer "the disk failed", and Android's disk layer has neither | `android/ui_shell/phone.blood:246`, `blood/ui_app/core/device.blood:10` | On the emulator: "Show in decoy" fails, and is off again after the next unlock. **Mended** on the branch (`tests/disk.sh`), and seen to hold over a lock. The defaults should go, so that the compiler refuses a layer without them. Two more layers lack both, by reading alone: `web-demo/blood/web/account.blood:34`, `mac/ui-shell/extensions/fill/fill_ext.blood:48` |
| 2 | **The passphrase was typed into a plain keyboard, and lost.** After the emergency code is chosen the field looks as if it had the keys. It has not, and Android was told of a plain text field (0x80001, not 0x81). The same fallback left a keyboard open over the list | `android/ui_shell/entry.blood:193` (`typing_now`) | Three times of three. The fallback is mine, of 28 December; since 5e6ed1ae the app names secret fields too. **Mended:** no keyboard opens then; a press on the field gives the right one. Still open: why the field does not get the keys after Android's picker |
| 3 | **The app ended itself after each AutoFill on Android 14.** Its window asked to be finished twice; the answer can be sent once. The login was filled all the same | `FillActivity.java:144` | 4 of 4 cold fills. Mine, of 27 December, and missed then. **Mended** (`tests/once.sh`): 2 of 2 without |
| 4 | **Neither the README's recipe nor the branch's own tests build.** The toolkit calls `std.crypto.reserve_wiping` and `wipe_spare`; its own std has neither, nor has `vulti/all-0.0.25` | `vulti/cloud-android-0.0.25`; also cloud-ios, cloud-linux, cloud-windows, ios-paste, apple-ios | `blood build` and `blood test pkg/ui/android` refuse. With the std of `apple-ui-0.0.25` (cf3bd4f7) both build. Only that branch and `cloud-ui-0.0.25` have the two |
| 5 | **The secure session's review of 27 December is mostly unanswered**, and must be before a real vault | toolkit, `BloodView.java:832-912`, `text_atlas_android.c:101` | By reading. Done: the frame's text is wiped after shaping (25c7c26b). Not done: characters of a secret run stay in the atlas and its keys; a late piece of typing can reach the next field; the keyboard is restarted by kind, not by field; composition in a secret field is taken; a delete without end is not capped |
| 6 | **Six of 43 checks are red on main** | `tests/{back,focus,sheet-scale,file-actions,nearby,workspace}.sh` | Four since fcccac0e (18:08 UTC, 29 December), `nearby` since 94efe4e6: nobody ran them after. They cut functions out of the sources by a line's text, and what they looked for was moved. With its cut put right `nearby` passes. `workspace` is another matter: the shared tests use `field_tabs`, which the pinned Android toolkit lacks, so the app's own tests do not check on Android |
| 7 | A press beside the text line of a secret field takes the keys away and closes the keyboard: about 21 of its 52 points answer | `blood/ui_app/screens/fields.blood:38-64` | Seen. The outer row passes the press on to nobody |
| 8 | Fourteen symbols or more have no drawable and show as a dot: three on the home screen, "Login" in the menu of +, the label "Work" | `android/ui_shell/symbols.py` | Seen, and counted by a search of the sources: `arrow.left.arrow.right`, `creditcard.fill`, `lock.shield`, `minus.circle`, `number.square`, `person.badge.key`, `photo.on.rectangle`, `play.rectangle`, `plus.circle`, `square.and.arrow.down`, `square.grid.2x2`, `tag.slash`, the filled filter sign, and the briefcase. No check counts them |
| 9 | Words of a Mac on a phone: "drop an image here" on the scanner | `core/os.blood` has no row for it | Seen |
| 10 | The page's colour runs in visible steps from left to right | gradient, Android renderer | Seen in software drawing; a phone may differ |
| 11 | A backup that was written is told as failed if the older copy cannot then be deleted | `Phone.java`, end of `replace` | By reading |

## Was, and is

| On the emulator | 28 December | Today, as pushed | With the branch |
|---|---|---|---|
| The vault of 28 December opens, its labels and its card are there | | yes | yes |
| Save a change | yes | **no** | yes |
| Locks when left | yes | yes | yes |
| A copy is gone after a minute | not seen | yes | yes |
| AutoFill in a page and in an app | yes, and ended afterwards (3) | the same | yes |
| Passkey: used, made, refused to another site | yes | yes | yes |
| Share sheet, Get | yes | yes | yes |
| Two apps join one vault | yes, Android 12 | **not shown** | the code is made and read; the second app then waits. Two apps on one Android 14 is no fair test, since the one behind may be stopped. Neither shown to work nor to be broken |

Android's checks on Linux: `test.sh` 10 and 45, `broken.sh` 16 of 16 seen: as before. Of all 43, 37 pass. The toolkit's Android tests, with the borrowed std: 54 of 56 (`android_tests.blood:154` and `:2603` expect older sizes); the renderer's three pass with `clang-23`.

## Keys and cryptography

`DeviceKeys.java`, `Passkeys.java`, `PasskeyActivity.java`, `Fill.java`, `Form.java` and `phone.c` are byte for byte those of 28 December. In `android/` no primitive, format, derivation, nonce, parameter, key handling or random generation was touched. ("Use the verified Android keyboard bridge" is about the keyboard.) `Phone.java`, `Eye.java`, `Nearby.java`, `entry.blood`, `phone.blood`, `paste.blood`, `photo.blood` and `item_camera.blood` were read whole, and are better than what they replace: tickets for late answers, a bounded import, a backup that keeps the older copy until the new one is there, cards' fields without a copy that nobody wipes, one lock for each absence, and the app's settings on the disk where a stand-in had been.

## Size, arm64, stripped

| | Bytes | gzip |
|---|---:|---:|
| 28 December, compiler 0.0.23 | 12,943,368 | 7,126,100 |
| 28 December's app, compiler 0.0.25 | 13,854,856 | 7,576,796 |
| Today | 13,989,240 | 7,710,895 |

So the compiler (with the newer toolkit) added 911 KB and two days of work 134 KB. 769 KB are `.blood_loc` and `.blood_blame`, tables for telling where a program stopped; with no crash reports (decision 63) it is worth asking whether an app needs them. The DEX is 222,288 bytes, as reported.

**Speed:** no table exists for Android, and an emulator shows none. Not judged.

## Decision 61

Yes: the phone shows the Mac's Blood screens, and `phone.patch` is 36 lines, no longer a look of its own. What differs is a phone's: Back, pickers, permission questions, the keyboard, sizes.

## Re-use

- Eleven patches (543 lines) lie over `blood/ui_app` at each assembly. `file-actions`, `file-menu`, `folder-actions`, `photo`, `item-camera`, `preview` and `licence` add arms and calls behind `s.handset`: they belong in the shared screens, where a change would break the build and not the patch.
- 25 or so checks copy functions out by `sed`. They run fast, but see the text and not the app: findings 1 to 3 went past all of them. One check that saves over Android's own layers was missing.
- The Android pin (8b779f47) is four commits behind its branch, and behind the shared toolkit (`field_tabs`).

## Documents

- `android/ui_shell/README.md` is 354 lines, most of them how to run each check: honest that no device was used, but the recipe does not build (4), and nowhere does it say that the app was not run.
- `reports/android/linux-sdk.md` gives sizes of builds with a stub for the library: true (the DEX agrees), and of little use. I did not repeat its earlier rows.
- `reports/android/ui-plan.md`: its section on the look is out of date.

## Wear

`watch/wear-preview` is five fixed pictures of a watch, with no phone behind them, as its README says. 18 lifecycle and 5 fixture checks pass, and its arm64 objects compile. It is no watch app: do not count it as one. It did not run on a watch image.

## Not checked

A phone; two devices joining; tailcat; the camera and what it reads (`Eye.java` was read alone); PDF and text previews, Take Photo and Scan ID on the device; other languages; the text sizes; TalkBack; the reminder; cards in split screen; whether anything of a secret stays in memory after a lock.

Said for the record: the second app ran for about 14 seconds before it was told to stay on the local network, so it may have asked a public relay. And d212c2f6 has another committer's name than the rule wants; the branch cannot be rewritten.
