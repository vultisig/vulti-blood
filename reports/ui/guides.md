# Guides: every place where the app sends a person out of it

2026-12-31, for the owner's "text hard to read, can you add helpful gifs, with what to click (with real screenshots)? ... do this for all external
actions". This is step 1, the inventory. Nothing is built yet.

**How it was made:** by reading `blood/ui_app` and the shells on the move's tree, `vulti-wip/app-0.0.27-d` 238107777. No screen was opened
for it. What our app does is from the source. **What the person meets outside (the steps, the names of buttons) is from memory unless a line says
otherwise: the shot is what settles it**, on the system version it is taken on.

## What it says in short

1. **46 rows below. Only the browsers' extensions have written steps today.** The rest have one sentence or a button, or nothing.
2. **"Set Up Codes In" is told nowhere in the app.** No text of `blood/ui_app` has the words; only a build script knows that macOS lists us there.
3. **Import says "Export it from the other app" and never how.** The app reads files of 8 password apps and 4 kinds of code export; for none is there a step.
4. **AutoFill's row names a path** ("System Settings › General › AutoFill & Passwords") **and opens it when pressed, but nothing says that it is a button**, nor what to tick there.
5. **Two of the three greys of the help text fail the contrast rule in the light theme**, by their colours in the source: below.
6. **We have most of the component:** the help sheet (`screens/d_help.blood`, `explain`) already plays numbered steps on one press, stands still afterwards, shows
   all as stills under Reduce Motion, and takes a tap on a step. It shows drawings. A guide is the same sheet with pictures in place of them.

## The inventory

"Link": what a press of ours opens. "Steps": what the person then does outside. "Today": what we show. Guide: **1** first, **2** next, **3** a sentence is enough, **–** none.

### Mac

| # | Errand | Where in our app | Link | Outside, steps | Today | Guide |
|---|---|---|---|---|---|---|
| M1 | Codes: "Set Up Codes In" | nowhere | none of its own; M2's opens the same page | 2: the page, then choose Vulti under "Set Up Codes In". Only a build that registers `otpauth:` is listed (`mac/ui-shell/bundle.sh`) | **nothing** | **1** |
| M2 | AutoFill and passkeys | Settings, AutoFill, "Safari and apps" | works by source: `ASSettingsHelper`, the page itself | 2: switch Vulti on; switch Passwords off, if one wants no second offer | the path, one line; help "Filling in browsers" (drawings) | **1** |
| M3 | Chrome, Brave, Edge, Arc, Vivaldi, Chromium | Settings, AutoFill, the browser's name | "Open Extensions" opens the page in that browser; "Show Folder" shows the folder in Finder | 5: Developer mode; Load unpacked, or drag the folder; choose it; puzzle piece; pin | 4 lines of text, 2 buttons | **1** |
| M4 | Firefox | the same | opens its debugging page; "Show File" | 3, and again after each restart of Firefox | 3 lines | 2 |
| M5 | Safari's extension | Settings, AutoFill, "Safari extension", Add | "Open Safari Settings" | 3: tick Vulti; Edit Websites; Allow for Other Websites. Toolbar if wanted | 4 lines | **1** |
| M6 | Import from Apple Passwords | menu +, Import Passwords; the empty list's button | file panel | without a file: 3 in Passwords (choose, Export to App, Vulti). With one: 2 | one line in help | **1** |
| M7 | Import from another app | the same | file panel | 3 to 5, by app: table below | "Import a CSV export" | **1** |
| M8 | Import codes | menu +, Import Codes | camera, file panel | 3 to 4: table below | one small grey paragraph | 2 |
| M9 | Backup folder | Settings, Backup and export, "Back up automatically…" | folder panel | 1: choose. That iCloud Drive or a stick is meant by it is said nowhere | the button | 2 |
| M10 | Emergency key and picture key | making a vault; Backup and export | save panel, Photos | 1 each, and where to keep it | text | 3 |
| M11 | Camera refused | any scan | "Open Camera Settings" opens Privacy, Camera | 1: switch on; macOS may ask to quit us | one line and the button | 2 |
| M12 | Local network refused | pairing, sync | none | 2: Privacy & Security, Local Network, switch on | **nothing says why no device is found** | 2 |
| M13 | Notifications refused | Inbox, the reminder's switch | none | 2 | one line, no button | 3 |
| M14 | SSH agent: `~/.ssh/config` | Settings, SSH agent | "Copy" | 2: paste into the file; a new Terminal | the lines to copy | 2 |
| M15 | Login item | the same | none | 2 | one line in an alert | 3 |
| M16 | An agent or a bot | Settings, agent setup | "Copy prompt" | 1: paste it there | numbered text | 3 |

### iPhone

| # | Errand | Where | Link | Outside, steps | Today | Guide |
|---|---|---|---|---|---|---|
| I1 | AutoFill and passkeys | Settings, AutoFill | works by source: `ASSettingsHelper` | 1 to 2 | the path, one line | **1** |
| I2 | Codes: "Set Up Codes In" | nowhere | as I1 | 1 | **nothing** | **1** |
| I3 | Import from Passwords or another app | + , Import | Files | as M6; as M7, then Save to Files | one line in help | 2 |
| I4 | Import codes from another app on the SAME phone | +, Import Codes | camera, Files | 3: the code is on this very screen, so a screenshot is needed | not said | 2 |
| I5 | Backup folder | as M9 | Files | 1 | the button | 2 |
| I6 | Camera, local network, Bluetooth and nearby, notifications refused | the scan; pairing; the watch | camera alone: our page in Settings | 1 each: a switch on our own page there | camera: one line; **the others: nothing** | 2 |
| I7 | The Apple Watch's app | Add device, Apple Watch | none | 2: the Watch app, Available Apps, Install; then open it. Passcode and Wrist Detection on | one line at a time | 2 |
| I8 | Safari's extension | | | | the iPhone app has none (`ios/ext`: AutoFill and Share) | – |

### Android

| # | Errand | Where | Link | Outside, steps | Today | Guide |
|---|---|---|---|---|---|---|
| A1 | AutoFill service | Settings, AutoFill | Android's own question; once it is on, from Android 14, the passkeys' page | 1 to 2 | one line | **1** |
| A2 | Passkeys (Android 14 and later) | the same row, pressed a SECOND time | as A1 | 2 | **nothing says to press again** | **1** |
| A3 | Chrome: "Autofill using another service" | the same line | none | 3: Chrome, Settings, Autofill services; choose; restart Chrome | half a sentence | **1** |
| A4 | Import | as I3 | the system's file page | as M7 | one line in help | 2 |
| A5 | Backup folder | as M9 | the system's folder page | 2: a folder, "Use this folder", Allow. Downloads itself is refused by Android | the button | 2 |
| A6 | Camera, notifications refused | a scan; the reminder | camera: our app's page | 2: Permissions, Camera | camera: one line | 2 |
| A7 | No screen lock or fingerprint | making a vault | not found by reading | 2 | to look at on a phone | 2 |

### Windows

| # | Errand | Where | Link | Outside, steps | Today | Guide |
|---|---|---|---|---|---|---|
| W1 | Windows Hello not set up | making a vault | none | 3: Settings, Accounts, Sign-in options, PIN | one sentence with the path | **1** |
| W2 | Chrome, Edge, Brave | Settings, AutoFill | the browser's page, Explorer | as M3 | as M3 | **1** |
| W3 | Firefox | the same | the same | as M4 | as M4 | 2 |
| W4 | Import, codes, backup folder | as M7 to M9 | file dialogs | the same | the same | 2 |
| W5 | Camera refused | a scan | `ms-settings:privacy-webcam` | 1 to 2: camera access, and for desktop apps | one line | 2 |
| W6 | SmartScreen at the install | before the app | – | 2: More info, Run anyway | a page for testers alone. An app cannot show this one: a web page must | – |
| W7 | Passkey provider of Windows | | | | we have none, and the row is hidden | – |

### Linux

| # | Errand | Where | Link | Outside, steps | Today | Guide |
|---|---|---|---|---|---|---|
| L1 | Chrome, Brave, Edge, Chromium | Settings, AutoFill | **none can work**: these browsers show a new tab in place of the address, so it is typed; "Show Folder" works | 6: type the address, then as M3 | the address as text | **1** |
| L2 | Firefox | the same | its page | as M4 | as M4 | 2 |
| L3 | The keyring: none, or locked | start | the keyring's own question | 1 | the system's box. TPM is off in what is built | 3 |
| L4 | Import, codes, backup folder | as M7 to M9 | the portal's dialogs | the same | the same | 2 |
| L5 | Camera | a scan | the portal asks; there is no settings page | 1 | "Turn on Camera in Settings", **which Linux does not have** | text to mend |

### The page in a browser (wasm), and the watches

| # | Errand | Today | Guide |
|---|---|---|---|
| X1 | The page: camera, the browser's own question; install as an app; downloads | the browser asks | 3 |
| T1 | Apple Watch: open the app, passcode, Wrist Detection | on the phone: I7 | with I7 |
| T2 | Wear OS: put it on the watch, pair it | the watch app is the released one with our core (`wear/app.sh`); its screens are not ours | – |

## Import: what the person does in the other app

What we read is from `blood/password_import/password_import.blood` and `blood/code_import/code_import.blood`. **The steps are from memory, every one: to be checked where the shot is taken.**

| From | Steps there |
|---|---|
| Apple Passwords | File, Export All Passwords to File; or without a file, Export to App |
| Safari (older macOS) | File, Export, Passwords |
| Chrome (Brave and Edge alike) | Settings, Password Manager, Settings, Export passwords, Download file |
| Firefox | Passwords, the ⋯ menu, Export passwords |
| 1Password | File, Export, the account; format CSV |
| Bitwarden | Tools, Export vault; format .csv, not .json |
| Dashlane | Settings, Export data, CSV |
| RoboForm | Options, Account & Data, Export, CSV |
| Keeper | Settings, Export, .csv |
| Google Authenticator | menu, Transfer accounts, Export accounts: codes to scan |
| Aegis | Settings, Import & Export, Export; not encrypted |
| 2FAS | Settings, Backup, Export; no password |
| A text file of `otpauth://` lines | – |

Not read, so no guide: LastPass and KeePass are not among the apps that the importer names. A CSV of theirs whose columns have the same names may go through; not tried.

## The help text: size and contrast

The Mac's sizes (`screens/look.blood`): body 13, callout 12, sub 11, small 10. The iPhone's are 3 to 4 larger. Colours on the light theme's two grounds,
by WCAG's formula; **4.5 is the least for text of these sizes**.

| Ink | On the page | In a box | |
|---|---|---|---|
| `dim`: the second line of every Settings row, 10 points | 4.11 | 3.87 | **fails** |
| `note`: footers, 11 points | 3.89 | 3.66 | **fails** |
| `soft`: hints, 12 and 10 points | 6.76 | 6.36 | passes, small |
| `word`: body | 14.44 | 13.57 | passes |

By a search of the screens' source, which misses calls written over several lines: about 95 texts are drawn in the three small sizes, half of them in 10 points.

**Proposed:** help text that a person must read to act: 13 points in `word`. Other second lines: 12 points, in an ink of at least 7.
`dim` and `note` darken until they pass everywhere. This departs from the released app's look, and with it the comparisons of
`visual-differences.md` move: A's and the coordinator's word is needed. The dark theme was not measured.

## Decided since (the owner, 31 December)

- **Simple pictures, few words, few bytes.** One to three small pictures for each guide, one short line under each, one button that opens the place. They play once, a tap
  goes to a step, and they stand still under Reduce Motion.
- **Drawings in the toolkit's own shapes first: 0 bytes of assets.** A real crop only where a drawing does not tell enough: 25 KB a picture, 300 KB a platform.
- Help text that one must read to act: 13 points in the body's ink. Other second lines: 12 points, contrast 7. No grey under 4.5 in either theme.
- The first guide, AutoFill and "Set Up Codes In", is on `vulti-wip/guides`: +2.5 KB of code and +0.5 KB of words in the wasm module, no picture files.

**Unchecked:** Apple's own words for "Set Up Codes In" in the ten languages are our translation; each wants a look at a system in that language. The drawings of
other programs' rows are from memory until the Mac agent has looked at the English ones.
