# The app's screens in Blood: what is there, what is left, in which order

2026-12-26. Swift read at vultisig/vulti `3f6bfc16`; the toolkit is upstream's Blood 0.0.23 (f3fc22cb), `pkg/ui`, unchanged.
The app is `blood/ui_app`. **Everything here ran on Linux with no window.** For macos-arm64 it is compiled to objects, not
linked and not run; no screen has been seen drawn. Its keys are software keys in a file: test vaults only.

## Answer

- **The first-vault path works end to end**, from the empty home to a second device: home, name, code, picture key, both checks,
  save, lock, unlock with the picture, the code or the other device, Get while locked, list, search, sort, detail, add, edit,
  delete, items, Add device, sync over the open link. The core is called directly, with no C between.
- **Of the 221 features 52 are built, 29 in part, 140 are not begun.** Of the 33 top-level states 20 are there; of the views about 60 of 159.
- **The Mac agent's own scripts pass, unchanged**: 486 lines of one device, 4 not (below); 185 of 185 lines with two devices, as two
  programs at once (Add device, an unlock by the other device, changes on both sides, the old key refused).
- **The toolkit is not what holds the rest up.** 23 features need something it has nothing for. 76 wait for the `shell` session's
  work to be joined on (camera, file panels, transport, Touch ID, Enclave), 22 for `system`, 11 for `secure`; most of the others are app work alone.
- **Two things must change before anyone uses it for real:** the secret fields (a stand-in now), and work beside the window: hiding a key
  in a picture stops it for a minute here (2.4 to 5.8 s in the Swift app on a Mac, which does it beside the window).

## The order

1. **Join what has landed:** `blood/ui_shell` and `blood/ui_keys` behind `app.device.Keys`, `Panels`, `Pictures`; then `secure`'s field behind
   `app.typed` and its clipboard behind `Board`; `system`'s menus and drop.
2. **Work beside the window** (a task, its answer as a message): hide, find and stretch a key, open, the quick store, health.
3. **The transport**: `blood/net` (tailcat) and Bonjour behind `app.link.Link`. The messages are the Swift app's already, so a Blood device
   and a Swift device can then be paired with each other. That is the first check to make.
4. **What the first vault still lacks:** auto-lock, backup, restore on a new device, vaults set up on two and three devices, activity, the inbox of
   locked saves, a new code and key, rename.
5. **Files, folders, pictures; then notes.**
6. **Sharing, automatic sync, co-signers, the SSH agent, agents.** Each is mostly model and little screen.

## The hard ones

- **The note editor** (107 to 110, 221). The Swift app lays its own format over Apple's text engine (`NSTextView`). `ui` has a field of one
  line. Either an `NSTextView` is embedded (`system`: a native view in a window) or an editor of our own is written: selection, undo,
  input methods, spelling, screen readers. I would embed. No other part of the app is worth an editor of its own.
- **The camera** (14, 19, 20, 76, 84). `blood/ui_shell/camera.blood` is written and not joined; a view of it must lie in the window. Until then an image is dropped.
- **Automatic sync** (163, 164). No screen of note, and the largest model of the app.
- **The extensions** (86, 87, 182 to 197) are other programs. This app only has their pages.
- **Rows out of view.** `ui` draws, and tells a screen reader, only what is in view; `a11y` has it.

## The 33 top-level states

| Met | States | Now |
|---|---|---|
| Starting | loading, locked | **there** |
| A first vault | vaultName, emergencyForm, emergencyKey, emergencyPicture, checkKey, keepBackup, secondDevice, unlocked | **there** |
| Opening it | keyOpen, emergencyOpen, noSuchVault, hosting, scanning (no camera), working, failed, finished | **there**; approve is shown as working |
| A second device | showQR | **there** |
| No vault here | restoreOffer | the line alone; restoring is not built |
| Setup on several devices | setupQR, pictureMadeOn, noPictureHere, checkScan | not yet |
| Questions in a run | approve, refreshAsk, rootLossAsk | not yet |
| Sharing | sharing, shareAsk | not yet |
| A watch | addDeviceChoice, addWatch, spareKey, codeOpen | not yet; needs `shell`'s Bluetooth |

## The views

`struct …: View` in `apple/Shared/UI` and `apple/Mac`: 159 by my count (the brief says 157). "There" is by reading, in the shape the first path needs.

| File | Views | There | Left |
|---|---|---|---|
| RootView | 26 | 15 | asks (codes, SSH, members), shared files, sharing's lines, drop |
| Common | 11 | 10 | ButtonPair |
| EmergencyViews | 24 | 13 | watch, picture on the other device, export, full screen |
| VaultViews | 36 | 13 | files and folders, usage, sharing, SSH, activity, backup, rename |
| ItemViews | 8 | 5 | scans, the Wi-Fi code |
| HealthViews | 11 | 3 | groups, breaches, change password |
| HelpViews | 12 | 1 | all help |
| Notes, photos, files, import, inbox, backup, agents, bots, extension, lost device, camera, menus | 31 | 0 | all |

## What differs from the Swift app where it is built

**Looks**
- Drawn by `ui`: one line height, no springs, no blur, no segmented controls; the symbols are SF Symbols by name, so a Mac must show whether each is there.
- The QR code is plain squares, without the shield in its middle. The picture with the key is not shown, only a sign for it.
- Menus are drawn by the app inside its window. An error is a line over the list, not an alert.
- Dates are in UTC and in one form for all languages.

**Doing**
- All work is on the thread that draws. The Swift app has most of it beside the window.
- A secret field can only be typed into, erased from the end, and replaced as a whole: no cursor, no paste, no input methods.
- One second device can be added to a vault on one; a vault of two or three is not extended. Its new emergency key is offered as a code, not as a picture.
- No time limits on a run and no pings on the link: a device that vanishes is noticed only by the person.
- A device whose identity key changed is refused, not asked about (`Repin`). A share from before a key change is not kept (`PrevShare`).
- The link sends summaries, not sketches, and JSON frames, not raw ones. The Swift app reads both.
- Get has no held Get, no record in the activity. A card's CVV half is not kept, so Get does not mention it.
- No auto-lock, no lock on sleep, no activity (so the decoy's activity is not kept either), no backup, no help.
- The files of the slots are all written again at each save, in an order that says nothing; the Swift app also gives them one time.

**The 4 script lines that fail:** "Backup and export" and "Activity" (not built), a new note (not built), and Unlock with no vault on the device. The last is
right: by the Swift source (`showUnlock`) that button is not there either.

## Tests

| | |
|---|---|
| Windowless tests (`test.sh`) | **21 of 21**: 2 of a vault and its keys, 3 of the QR code, 14 of screens (one sends every message to every screen), 2 of two devices in one program |
| Broken copies (`broken.sh`) | **25 of 25 caught**, each breaks one thing |
| Scripts, one device (`walk.sh`) | 486 lines good, 4 not |
| Scripts, two programs (`pair.sh`) | 185 good, 0 not |
| QR codes (`qr-check.sh`) | 97 codes of npm's encoder, 21 to 161 modules: read, and made again module for module under its mask |
| Words (`words.py`) | 179 texts, all in the app's own tables |
| Traps | none in any run |

What each screen tells a screen reader is in `reports/ui/walk/`, to be laid beside the Mac's runs. Two faults were found by these tests and mended: a change made
at the same moment on both devices did not reach the other one, and with no window host the window's loop never ended.
Get's first walk said "well" for every line and had found nothing, since the Mac's script only shows; `scripts/got.txt` now says what must be there.

## Speed and size

4 cores of a shared Xeon at 2.1 GHz, release, no window: what the thread that draws is held by.

| | One login | 10,000 logins |
|---|---|---|
| Make a code from its passphrase | 0.17 s | |
| Hide the key in a picture | **58 s** | |
| Read a picture key | 0.9 to 1.1 s | |
| Open | under 0.05 s | **7.0 to 8.1 s**, of which about 2 the quick store |
| Save one login | under 0.05 s | **3.7 s**, of which about 3.1 the quick store |
| Password health | under 0.05 s | 3.5 s |
| Lock | under 0.05 s | 0.4 s |
| Scroll, search, sort | under 0.05 s | under 0.05 s |

Most of an open is the core's check of every record (3.4 s of it in `reports/mac/speed.md`, where the Rust takes 6.2). The quick store is written whole after each change, as in
the Swift app, which does it beside the window; it is also counted twice here, for its filler.

**Stripped, Linux x86-64: 6,545,672 bytes**, everything in it: core, screens, toolkit. A program of one button and one field on the same toolkit is 1,037,096, so core and
screens are about 5.5 million together. Beside it: the Swift app's own code is 8,337,868 (arm64, screens and models, without its core). Different processors
and different contents: only a Mac build compares them. Get, Add device and the link added 449,112.

## The prototype, `blood/ui_proto`

Back to life on today's ports and Blood 0.0.23: **6 of 6** windowless tests, compiled for macos-arm64 (105 objects), not linked. Two things look different: lists by folder and label
have no letter headings, and "Weak." is a sentence of its own. Its lock file, which held 0.0.22, is gone. `ui_app` takes its place from here.

## Every feature

"Toolkit has" is upstream's `ui` 0.0.23. "nothing" is a gap of the toolkit or of the system's side. **built** means it works in the walks or tests above, not that it was seen on a Mac.

### First run and setup: 4 built, 3 in part, of 12

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 1 | "How Vulti works" sheet on the first start | not yet | sheet, text, images as pictures | the help text and its pictures |
| 2 | Choose how many devices the vault gets: one, two or three (three recommended) | **built** | all |  |
| 3 | Name the vault, typed twice, with a warning that the name can't be recovered | **built** | all but the secret field | secure: field |
| 4 | Make a one-device vault: this Mac with a QR code (and passphrase) or a picture key, both checked before the vault is saved | **built** | all but the secret field and the picture on screen | secure: field; shell: file panel, camera; work beside the window |
| 5 | Make a two-device vault with an emergency key | not yet | all | shell: transport. The runs are the same messages as Add device |
| 6 | Make a three-device vault | not yet | all | the relay between two guests and their own session |
| 7 | See each step of joining, with the device names | part | all | built for the two steps of Add device |
| 8 | Join as a new device by scanning the code of the first | part | all | built for a vault that was on one device; shell: camera, transport |
| 9 | Cancel a setup or any other run half way | **built** | all | no time limits yet |
| 10 | "No vault on this device. Create one with that name?" (only on a Mac with no vault at all) | part | all | the wording with "Create one" |
| 11 | Identity problem banner, "Make a new key" | not yet | all | shell: identity keys |
| 12 | "Software key" mark when the Mac has no Secure Enclave key | not yet | all | shell: identity keys |

### Unlock and lock: 5 built, 3 in part, of 15

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 13 | Unlock with another device: this Mac shows the code | **built** | all | shell: camera, transport |
| 14 | Unlock with another device: this Mac scans the code | **built** | all | shell: camera, transport |
| 15 | Unlock a one-device vault: scan its QR code and type the passphrase, or use its picture key | **built** | all but the secret field | secure: field; shell: file panel, camera |
| 16 | Unlock by a co-signer (Apple Watch) near by | not yet | all | shell: Bluetooth; needs a watch |
| 17 | A code read from a picture or a dropped image instead of the camera | part | nothing for a drop | system: file drop; shell: Core Image to find a code in a photo (here: clean codes only) |
| 18 | "Not a Vulti code" for any other code; a note for a passkey sign-in code | part | all | the passkey note |
| 19 | The camera opens by itself when another device shows a code to scan | not yet | all | shell: camera, transport |
| 20 | Allow the camera, or open its settings when it was refused | not yet | all | shell: camera |
| 21 | Show this vault's code again to link one more device while unlocked | not yet | all | app work |
| 22 | Lock button | **built** | all |  |
| 23 | Locks after 15 idle minutes (10 more while a question waits, not during a run) | not yet | a timer (`every`) | app work |
| 24 | Locks when the Mac sleeps, the screen locks or the account switches | not yet | nothing | shell: `lock_on.blood` has it |
| 25 | Locks when the window closes, and quits unless the SSH agent is on | part | window close ends the app | system: close without quit |
| 26 | A second copy of the app brings the first to the front and quits | not yet | nothing | shell: `app.blood` has it |
| 27 | Add device locks the open vault first, and the run goes on | **built** | all | here the vault stays open until the new device has saved, then opens again at the new key |

### Locked home and Get: 6 built, 2 in part, of 16

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 28 | Get: type a site, app or file, one device check, see the login | **built** | all | shell: Touch ID |
| 29 | Get finds nothing: "None found", Add, or "Try the full site" | **built** | all | Add there (39) |
| 30 | Hold Get for half a second: searches what the decoy vault shows | not yet | no long press: `on_input` gives down and up | app work, and the decoy's own store |
| 31 | Reveal and copy from a found card | **built** | all | secure: clipboard |
| 32 | A copied secret leaves the clipboard after 60 s, and at quit | part | the clipboard, not concealed and not cleared | secure: clipboard |
| 33 | Get slows down after many misses or many hits | **built** | all | shell: the keychain item and the boot clock (`Now.Item`, `SetItem`, `Boot`); a refusal's line in the activity |
| 34 | Edit a login while locked | not yet | all | the inbox of locked saves |
| 35 | Get a card, an ID, a Wi-Fi network or a secret key | **built** | all | a card's CVV half is not kept yet |
| 36 | Show a Wi-Fi network's QR code from a found card | not yet | all: the code is drawn by the app | app work |
| 37 | A found file: "Unlock to open"; a file shared with me: Open, Save | not yet | all | files |
| 38 | See the one-time code of a found login, with its countdown | **built** | all |  |
| 39 | Add while locked, from +: login, note, card, file, ID, Wi-Fi, secret key | not yet | all | the inbox of locked saves; system: menus |
| 40 | Drop files on the locked home to save them | not yet | nothing | system: file drop |
| 41 | Scan, Unlock and Add vault buttons; the version at the foot | part | all | the version at the foot |
| 42 | Several vaults on one Mac: each opened by its typed name, none of them listed | **built** | all |  |
| 43 | Leave a shared vault from the locked home | not yet | all | sharing |

### The list and search: 9 built, 2 in part, of 14

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 44 | The list, in letter sections, with a letter grid from 40 rows | **built** | all: `VList` | a11y: rows out of view are not told |
| 45 | Search | **built** | all | system: menus (the app draws its own) |
| 46 | Passwords or Files | **built** | all | system: menus (the app draws its own) |
| 47 | Sort by name, newest, recently changed, label, user name, or retired | **built** | all | system: menus (the app draws its own) |
| 48 | Show only one kind: passwords, files, 2FA, cards, IDs, Wi-Fi, notes, secrets | **built** | all | system: menus (the app draws its own) |
| 49 | "2FA by kind" | not yet | all | app work |
| 50 | Recently used at the top | **built** | all |  |
| 51 | Several accounts of one site under one row | **built** | all |  |
| 52 | Groups by label or user name that fold; Show more | **built** | all |  |
| 53 | A row's menu: share, decoy, move | not yet | no menu at the pointer | system: right-click |
| 54 | The pill: this vault, shared, decoy, and "with me" | part | all | sharing |
| 55 | The + menu | **built** | all | system: menus |
| 56 | "Preparing Get and AutoFill" and "Syncing with your other device" lines | not yet | all | work beside the window |
| 57 | How the devices are linked (local, direct or relay), at the foot | part | all | the way (local, direct, relay): shell |

### Logins and editing: 9 built, 3 in part, of 14

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 58 | Add a login | **built** | all but the secret field | secure: field |
| 59 | See a login | **built** | all but the secret field | secure: field |
| 60 | Edit a login | **built** | all but the secret field | secure: field |
| 61 | Delete a login | **built** | all but the secret field | secure: field |
| 62 | Retire a login, and restore it | **built** | all but the secret field | secure: field |
| 63 | Notes on a login | part | no field of several lines | secure or a text engine: the stand-in only adds at the end |
| 64 | Other addresses of the same login | **built** | all |  |
| 65 | Label, from the list or "Your own" | **built** | all |  |
| 66 | Quick access on or off for one login | **built** | all |  |
| 67 | Password history | **built** | all |  |
| 68 | When and where it was used | part | all, bars too | the usage page |
| 69 | Open the site | not yet | nothing | system or shell: open a link |
| 70 | Other two-factor way (text message, email, app, key) and where it goes | part | all | shown, not edited |
| 71 | Two devices changed one login: Update, Keep both or Discard | not yet | all | app work |

### Passwords and generator: 2 built, 1 in part, of 3

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 72 | Generate a password | **built** | all |  |
| 73 | Choose words (2 to 5), numbers and special characters | **built** | all |  |
| 74 | Strength of a password | part | all | shown in Health only |

### One-time codes: 3 built, 1 in part, of 11

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 75 | See and copy a login's code, with its countdown | **built** | all |  |
| 76 | Add a code with the camera or a picture of the QR | not yet | nothing | shell: camera, Core Image |
| 77 | Add a code by typing the setup key | **built** | all |  |
| 78 | Remove a code | **built** | all |  |
| 79 | Keep the code split over two devices, or whole on one ("Code on one device") | part | all | the switch is there, the other half is not sent |
| 80 | Get a split code: the other device sends its half | not yet | all | messages over the link |
| 81 | See the code or the card's CVV here instead ("Show code") | not yet | all | messages over the link |
| 82 | Ask the vault's owner for a code (as a member) | not yet | all | messages over the link |
| 83 | Add a code from an otpauth link opened on the Mac | not yet | nothing | system: incoming links |
| 84 | Import codes: Google Authenticator by camera or picture | not yet | nothing | shell: camera |
| 85 | Import codes from an Aegis, 2FAS or otpauth file | not yet | all | shell: file panel |

### Passkeys: 0 built, 0 in part, of 3

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 86 | Create a passkey on a site | not yet | nothing: another program | shell: AutoFill extension |
| 87 | Sign in with a passkey | not yet | nothing: another program | shell: AutoFill extension |
| 88 | See that a login has a passkey, and remove it | not yet | all | app work |

### Cards, IDs, Wi-Fi and secrets: 4 built, 2 in part, of 10

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 89 | Add and edit a card, with its network | **built** | all |  |
| 90 | Scan a card from a picture | not yet | nothing | shell: Vision |
| 91 | Add an ID, with date pickers | part | no date picker | the date is typed |
| 92 | Scan an ID from a picture | not yet | nothing | shell: Vision |
| 93 | Add a Wi-Fi network, by hand or from its code | part | all | from its code: shell, camera |
| 94 | Show a Wi-Fi network's QR code | not yet | all | app work |
| 95 | Add a private key or an API key | **built** | all |  |
| 96 | See, reveal and copy an item's fields | **built** | all |  |
| 97 | Delete an item | **built** | all |  |
| 98 | Up to four photos on an item | not yet | images in a window | shell: file panel, ImageIO |

### Files, pictures and notes: 0 built, 0 in part, of 13

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 99 | Add a file | not yet | all | shell: file panel; the blob store |
| 100 | A file over 16 MB is refused | not yet | all | shell: file panel; the blob store |
| 101 | Preview, open in Quick Look, and export a file | not yet | images; no Quick Look, no PDF | shell: Quick Look |
| 102 | A file not on this Mac yet says so and is fetched from another device | not yet | all | files over the link |
| 103 | Rename, edit or delete a file | not yet | all | the blob store |
| 104 | Drop files on the list, a folder, or the Dock icon; "Open With" | not yet | nothing | system: file drop, Open With |
| 105 | Add pictures from a file, Photos, or an iPhone's camera | not yet | nothing | shell: Photos, Continuity Camera |
| 106 | Look through pictures: arrows, Left and Right, Esc | not yet | images, keys | app work |
| 107 | New note, saved as you type; an empty one goes | not yet | nothing: no text engine for rich text | **hard**: see below |
| 108 | Format a note: headings, bold, italic, strike, checklist, bullets, numbers, quote, code, link, table | not yet | nothing: no text engine for rich text | **hard**: see below |
| 109 | Tick a box and open a link in a note | not yet | nothing: no text engine for rich text | **hard**: see below |
| 110 | Pictures inside a note | not yet | nothing: no text engine for rich text | **hard**: see below |
| 111 | A note's menu: move, show in decoy, shared, delete | not yet | all | system: menus |

### Folders: 0 built, 0 in part, of 3

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 112 | Make, rename and delete a folder | not yet | all | app work |
| 113 | Go in and out of folders | not yet | all | app work |
| 114 | Move a file or folder, by menu or by dragging | not yet | a drag inside the window | system: menus |

### Import and export: 0 built, 0 in part, of 5

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 115 | Import passwords from a CSV file | not yet | all | shell: file panel |
| 116 | Import while locked: the file waits for the unlock | not yet | all | system: Open With |
| 117 | Move the CSV to the Trash afterwards | not yet | nothing | shell: Trash |
| 118 | Take logins from Apple Passwords' "Export to app" | not yet | nothing | Swift only (`shell-inventory.md`) |
| 119 | Export everything as CSV | not yet | all | shell: file panel |

### Backup: 0 built, 0 in part, of 5

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 120 | Save an encrypted backup | not yet | all | shell: file panel, kept folder |
| 121 | Restore from a backup into the open vault | not yet | all | shell: file panel, kept folder |
| 122 | Automatic backup to a folder (one-device vault): change folder, include files, stop | not yet | all | shell: file panel, kept folder |
| 123 | "No backup yet" banner, with Back up and "Not now" | not yet | all | app work |
| 124 | Restore on a new device from a backup and the emergency key or another device | not yet | all | shell: file panel |

### Emergency key: 5 built, 4 in part, of 13

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 125 | Choose the key's form: a picture, or a QR with a passphrase of 8 or more | part | all | both forms for one device; a code alone for two |
| 126 | Hide the key in a gallery picture or one of your own | part | an image needs an open window | gallery built, own picture: shell, file panel |
| 127 | Save the key image: file, drag out, or full screen | part | no drag out | system: drag out; shell: file panel |
| 128 | Check that the saved key works | **built** | all |  |
| 129 | "Saved on my other device", and "not saved" banner until checked | **built** | all |  |
| 130 | A new key picture goes to the other device | not yet | all | the picture over the link |
| 131 | Make a new code and key (one-device vault); the old key stops working | not yet | all | app work: the core has `newKeysFinalize` |
| 132 | Keep the backup and key: the last pages of a one-device setup | **built** | all | the two backup buttons: 120, 122 |
| 133 | Open the vault with the emergency key: scan, choose or drop, then the vault's name | **built** | all | shell: camera, file panel |
| 134 | "Opened with your key": what to do next | part | all | the line, not the page |
| 135 | Add a device after opening with the key | **built** | all | shell: transport |
| 136 | Replace a lost device with the emergency key | not yet | all | app work: the same run in a vault of two or three |
| 137 | In the decoy, making an emergency key looks the same, but the key is for show | not yet | all | app work |

### Decoy vault: 1 built, 1 in part, of 5

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 138 | Show an entry in the decoy | part | all | the pill, not the menu |
| 139 | Use retired logins as decoys (on by default) | not yet | all | app work |
| 140 | Any other valid name opens the decoy vault; it looks like a real one | **built** | all |  |
| 141 | What is done in the decoy goes in its own activity | not yet | all | activity |
| 142 | Delete vault from the decoy deletes everything on this Mac | not yet | all | app work |

### Sharing: 0 built, 0 in part, of 11

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 143 | Choose what is shared: everything, or by kind | not yet | all | a phase of its own; shell: transport, second account |
| 144 | Share or stop sharing one entry | not yet | all | a phase of its own; shell: transport, second account |
| 145 | Show a share code (QR, Copy code, Send code) | not yet | all | a phase of its own; shell: transport, second account |
| 146 | "Share with ‹name›?" Share or Don't | not yet | all | a phase of its own; shell: transport, second account |
| 147 | Progress of a share, files after | not yet | all | a phase of its own; shell: transport, second account |
| 148 | Take shared logins by scanning someone's code | not yet | all | a phase of its own; shell: transport, second account |
| 149 | Share with another account on this Mac; "Use" or "Not now" there | not yet | all | a phase of its own; shell: transport, second account |
| 150 | What a member may see and change: one page per member | not yet | all | a phase of its own; shell: transport, second account |
| 151 | Remove a member | not yet | all | a phase of its own; shell: transport, second account |
| 152 | A member's edits and new logins come back to the owner | not yet | all | a phase of its own; shell: transport, second account |
| 153 | A member edits a shared note, or opens a shared file | not yet | all | a phase of its own; shell: transport, second account |

### Devices and joining: 2 built, 0 in part, of 9

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 154 | The vault's devices, with last sync | not yet | all | app work |
| 155 | Add a third device, or replace one | not yet | all | app work: the run of three |
| 156 | Join an existing vault as the new device | **built** | all | shell: camera, transport |
| 157 | "‹name› will refresh its key" question | not yet | all | app work: `Repin`, the signing root |
| 158 | "SSH keys for two devices will stop working" question | not yet | all | app work: `Repin`, the signing root |
| 159 | Rename the vault | not yet | all | app work: `RenameHost` |
| 160 | "Hasn't synced in a month. Still have it?" | not yet | all | app work |
| 161 | Where the key is stored | not yet | all | shell: keys |
| 162 | Delete the vault from this Mac, by typing DELETE | **built** | all |  |

### Sync: 0 built, 2 in part, of 6

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 163 | Devices sync by themselves when both are open on the same network | not yet | all | shell: Bonjour; AutoSync is the largest model of all (2,900 lines) |
| 164 | Locked devices sync too: Get finds what the other just saved | not yet | all | as 163 |
| 165 | Sync away from home, over tailcat or iroh | not yet | all | shell: tailcat in Blood is there (`blood/net`) |
| 166 | After an unlock the link stays open and carries each change | part | all | built over the stand-in; no pings, no time limit |
| 167 | Files follow the sync, with progress | not yet | all | files |
| 168 | A device left behind by a key change is told so | part | all | the refusal, not the banner |

### Inbox and reminders: 1 built, 2 in part, of 3

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 169 | Inbox: what arrived, what waits, and the connections with their last try | part | all | automatic sync: what arrived, the last try |
| 170 | Remind me about unsynced passwords (daily at 10:00, once a save is 12 hours old) | built | all | |
| 171 | "Saved. Joins the vault at next unlock." and the row that waits | part | all | the row is there; the line comes with the locked forms (34, 39) |

### Co-signers: 0 built, 0 in part, of 3

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 172 | See the vault's co-signers in Settings | not yet | all | app work |
| 173 | Remove a co-signer (it needs a new emergency key) | not yet | all | app work |
| 174 | Add a co-signer (Apple Watch) | not yet | all | shell: Bluetooth |

### SSH agent: 0 built, 0 in part, of 7

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 175 | Turn the SSH agent on; the line for ~/.ssh/config, with Copy | not yet | all | the agent's own program |
| 176 | Menu bar item while the agent is on; opens at login | not yet | nothing | system: status item |
| 177 | Make an SSH key on this Mac (Secure Enclave, Touch ID) | not yet | all | shell: Secure Enclave; the agent |
| 178 | Make an SSH key that two devices sign with | not yet | all | shell: Secure Enclave; the agent |
| 179 | Paste an existing SSH key; copy the public key | not yet | all | shell: Secure Enclave; the agent |
| 180 | Sign in to a server with a key on this Mac | not yet | all | shell: Secure Enclave; the agent |
| 181 | Sign with two devices: "Sign once", "Allow for 15 minutes", Decline | not yet | all | shell: Secure Enclave; the agent |

### Browser extension: 0 built, 0 in part, of 12

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 182 | Steps to add the extension, per browser | not yet | page 182 alone | another program: helpers and extensions |
| 183 | Fill a login from the popup or with Shift-Command-L | not yet | page 182 alone | another program: helpers and extensions |
| 184 | Search and copy in the popup | not yet | page 182 alone | another program: helpers and extensions |
| 185 | Add or edit a login in the popup | not yet | page 182 alone | another program: helpers and extensions |
| 186 | "Save?" after signing in with a new password | not yet | page 182 alone | another program: helpers and extensions |
| 187 | Generate a password in the page | not yet | page 182 alone | another program: helpers and extensions |
| 188 | Fill a card (vault unlocked) | not yet | page 182 alone | another program: helpers and extensions |
| 189 | Fill a one-time code; ask the other device or the owner for it | not yet | page 182 alone | another program: helpers and extensions |
| 190 | Save a 2FA code from the page's QR or setup key | not yet | page 182 alone | another program: helpers and extensions |
| 191 | Fill on another address adds it to the login | not yet | page 182 alone | another program: helpers and extensions |
| 192 | Safari extension: the same popup | not yet | page 182 alone | another program: helpers and extensions |
| 193 | Only Vulti's own signed helpers may talk to the app | not yet | page 182 alone | another program: helpers and extensions |

### AutoFill (system): 0 built, 0 in part, of 4

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 194 | Turn Vulti on for Safari and apps | not yet | page 194 alone | another program: the AutoFill extension |
| 195 | Fill a password in Safari or an app | not yet | page 194 alone | another program: the AutoFill extension |
| 196 | A warning when the site is only similar; search for another | not yet | page 194 alone | another program: the AutoFill extension |
| 197 | Fill a one-time code (macOS 15 or newer), waiting for the other device | not yet | page 194 alone | another program: the AutoFill extension |

### AI agent tools: 0 built, 0 in part, of 10

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 198 | Connect Claude Code, Codex or another agent by the bundled helper | not yet | all | the helper's socket: shell |
| 199 | Allow an agent: which logins, for how long | not yet | all | the helper's socket: shell |
| 200 | Banner while an agent has access; End | not yet | all | the helper's socket: shell |
| 201 | An agent changes a password: start, fill, commit or abort | not yet | all | the helper's socket: shell |
| 202 | An agent checks that a login still works | not yet | all | the helper's socket: shell |
| 203 | An agent sorts logins: label, site, user name, second factor, note, retire | not yet | all | the helper's socket: shell |
| 204 | An agent moves a secret out of notes, converts an entry, adds a secret | not yet | all | the helper's socket: shell |
| 205 | An agent lists and settles pending saves | not yet | all | the helper's socket: shell |
| 206 | A bot asks for logins: allow for a day, week, month or year, or decline | not yet | all | the helper's socket: shell |
| 207 | Each bot's logins: ask first or always available; end access | not yet | all | the helper's socket: shell |

### Health report: 1 built, 1 in part, of 4

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 208 | Reused, weak and to-change passwords, with counts | **built** | all |  |
| 209 | Not used in six months, with Retire | part | all | no Retire beside each |
| 210 | Change password on the site | not yet | nothing | system: open a link |
| 211 | Check passwords against known breaches | not yet | all | the network; asks first |

### Activity: 0 built, 0 in part, of 1

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 212 | Last 100 events of this vault | not yet | all | activity: the core has it |

### Settings, help and the app itself: 1 built, 4 in part, of 9

| # | Feature | Now | Toolkit has | Waits for, or left |
|---|---|---|---|---|
| 213 | Settings page | part | all | Delete vault alone |
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | not yet | all | goes with iroh |
| 215 | Help topics, and (?) buttons that go after "Got it" | not yet | text and pictures; a second window | app work: 11 languages of help |
| 216 | Vulti Help window (Command-?) | not yet | text and pictures; a second window | app work: 11 languages of help |
| 217 | Docs, Privacy, Terms and Version | not yet | nothing | system: open a link |
| 218 | Error message in one alert | part | all | a line, not an alert |
| 219 | Eleven languages, light and dark | part | light and dark by hand | system: the system's look; dates and numbers by language |
| 220 | Window at least 460 by 600; no "New" menu item | **built** | all |  |
| 221 | Keys: Return for the main button, Esc for Cancel, note shortcuts | part | all | system: menus and their keys |
