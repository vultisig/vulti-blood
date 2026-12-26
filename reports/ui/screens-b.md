# Group B: passwords, codes, passkeys, items, files, notes, folders, health, activity

48 rows of `screens-plan.md` (72 to 114 and 208 to 212). Swift read at vultisig/vulti `3f6bfc16`; line numbers are of that commit.
**Everything here ran on Linux with no window. Nothing has been seen drawn, and nothing has run on a Mac.** Test vaults only.

## State

| Section | Rows | Built | In part | Not begun |
|---|---|---|---|---|
| Passwords and generator | 72-74 | 2 | 1 | 0 |
| One-time codes | 75-85 | 4 | 3 | 4 |
| Passkeys | 86-88 | 1 | 0 | 2, another program (the AutoFill extension) |
| Cards, IDs, Wi-Fi, secrets | 89-98 | 6 | 3 | 1 |
| Files, pictures, notes | 99-111 | 3 | 2 | 8 |
| Folders | 112-114 | 2 | 1 | 0 |
| Health report | 208-211 | 3 | 0 | 1 |
| Activity | 212 | 0 | 1 | 0 |
| **All** | **48** | **21** | **11** | **16** |

"Built": it works in the tests below. It does not say that it looks as the Swift does; see "Looks".
8 of the 21 were built by the first screens session (72, 73, 75, 77, 78, 89, 97 and 208). Rows 89, 97 and 208 are made anew here. So are 95 and 96, which are in part: Copy of a key, below.

## What was run

| | |
|---|---|
| Our tests | 53 of 53: `tests/items_model_tests.blood` 11, `tests/items_tests.blood` 15, `tests/files_tests.blood` 16, `tests/import_codes_tests.blood` 5, `tests/scan_tests.blood` 6 |
| All fast tests of the app | 171 of 171, toolkit `12810856` |
| Broken copies, `tests/items_broken.sh` | 74 of 74 caught: the 2 of the Return key and the 8 of Quick Look now; 53 just before the pictures were added, and then the 9 of the pictures and 2 old ones that had stopped doing their work after a change of the forms |
| `words.py` | none of ours is in no table |

Three broken copies of the items were missed at first; the tests now look for what they break.
`walk.sh`: 487 good, 3 not (New Note, Activity in Settings, and one that was known). `pair.sh`: 185 good, 0 not.
The two tests with the tag `slow` pass, but the picture key's takes longer than its limit of 90 seconds here.

## Cards, IDs, Wi-Fi and secrets (89-98), ItemViews.swift

| Row | Swift | Here |
|---|---|---|
| 89 | `ItemForm` 93-615 | built; the network is told by the number unless chosen, "—" is none |
| 90, 92 | `scan`, `read` and what they fill in 476-539, CardScan.swift, ItemScan.swift 54-109 | built, on a stand-in for the panel and for what the Mac reads in a photo: the number, name and expiry of a card; an ID by its barcode, its lines for machines or its print. The photo is not kept with the item yet (98) |
| 91 | `dateRow` 404-441 | built with a STAND-IN for the Mac's date field: typed, or turned by day, month and year; it begins at today |
| 93 | `WifiScanSheet` 620-669, `scannedWifi` 541-552 | **in part:** from a chosen picture of the code; not with the camera |
| 94 | `WifiQRSheet` 956-981 | built. A reader is told the network's name, never the code |
| 95 | tabs 289-308, "Reveal to edit" 376 | **in part** (Copy); SSH key as a third tab. Making an SSH key in the Mac or for two devices is group D's |
| 96 | `ItemDetail` 687-833, `ItemValueRow` 897-952, card numbers 889-895 | **in part** (Copy of a key): numbers in groups, dates as they are read, unknown fields masked |
| 97 | 821-831 | built; the question says what goes |
| 98 | `photosRow` from 444, `ScanPhotos` in ItemScan.swift | not yet: needs the blob store and images in a window |

- **A key is kept out of the toolkit's secret block.** That block holds 1,024 bytes and drops line breaks, so a stored key would have come back broken or empty after an edit.
  Fields of several lines lie in a buffer of our own that is wiped, and a stored value that does not fit is left as it is stored. The cost: these fields have no caret, no secure keyboard
  input. **Copy of a key goes past the toolkit's guard: that it is cleared after 60 seconds (Clipboard.swift), or after a crash, is not proven.** It stays so until the toolkit copies
  a text of any length byte for byte; it cannot go in pieces, since a clipboard holds one text.
- **Three things differ from the version before:** a stored private key is hidden in the form until asked for (it was shown at once); a date that is no day cannot be saved, unless it was stored so; a name that an older version gave a card goes at the next save, as in the Swift.
- One small difference from the Swift: it hides a new key as soon as the first letter is typed. Here only a key that was there when the form opened is hidden.
- "Show in decoy", "Shared" and the last use are not on the page yet: groups C and D have those models.

## Codes from a picture (76, 84), VaultViews.swift 1385-1420 and ImportViews.swift 256-340

- **Both in part:** a site's setup code, and Google Authenticator's transfer codes one picture after another, are read from a chosen picture. The camera's view is not joined, so the button opens the panel at once instead of the Swift's sheet.
- A setup code fills an empty site and username, as in the Swift; the typed setup key now does that too.
- A picture that comes after its form was closed, or for another form, fills nothing.

## Codes from a file (85), ImportViews.swift 111-256

- Built, on a stand-in for the panel: an Aegis or 2FAS export or a text file of otpauth:// links is read and placed beside the window; a code that fits several logins is asked; all are saved at once.
- At Import the codes are placed anew, as the vault may have changed. Two codes put on one login by hand: the second makes a new login (the Swift saves the second over the first).
- STAND-IN: the logins to choose from open under the row (a pop-up menu in the Swift). The sheet draws 300 codes at most and imports all.

## Files (99-103), FileViews.swift and BlobStore.swift

| Row | Swift | Here |
|---|---|---|
| 99 | the + menu VaultViews.swift 133-157, `FileForm` 11-87, `VaultFiles.seal` in BlobStore.swift | built, on a stand-in for the panel. Sealed beside the window, into the folder that is open |
| 100 | `pickedFile`, AppModel.swift 2475-2497 | built: 16 MB is taken, one byte more is not read and is told |
| 101 | `FileDetail` 89-205, `FilePeek` 207-317, `preview` and `clearPreviews` AppModel.swift 3119-3139 | **in part.** Export, Open in Quick Look and the first lines of a text are built. Not yet: the preview of an image or a PDF |
| 102 | 129-136, `isHere` AppModel.swift 3103 | **in part:** the page says so and offers nothing; it changes once the file is here. Files do not come over the link yet |
| 103 | `FileForm` 11-87, `edited` in BlobStore.swift, Delete 144-170 | built: the label and the notes change and nothing else; a deleted file's blob leaves this device (VaultOps.swift 106) |

- What was picked, the opened file and its first lines are wiped at Cancel, Back and Lock. **The lines of the preview are drawn as plain text**, as in the Swift: the toolkit's own buffers of a drawn text are not wiped.
- A save that is refused keeps the form with the file and leaves no blob; the Swift leaves the blob. A file that is locked away while it is sealed can leave one blob that nothing names, as in the Swift.
- **The decrypted copy for Quick Look** lies in a folder of ours alone (0700) in the app's temporary folder. It goes when Quick Look closes, at Lock, at the app's end, and at the first turn after a start.
  One that cannot be deleted is told and tried again. It is written on the drawing thread (16 MB at most), so that none can be written after a Lock. Back does not close Quick Look, as it does in the Swift.
  The Mac's layer needs two lines: `app.host.Now.LookCopy` and `LookGone`, over `app.looks` with `NSTemporaryDirectory`.
- What kind a file is (its MIME type) comes from a table of 30 endings, a STAND-IN for the Mac's own (AppModel.swift 2488).
- "Shared" and the last use are not on the page yet, as for the items.

## Folders (112-114), VaultViews.swift

| Row | Swift | Here |
|---|---|---|
| 112 | New Folder 146, sheet 885-933 (360 by 180 at least, 921), Rename and Delete in the row's menu 816-819, question 98-109 and 636-645 | all three; a name that is taken is refused with the Swift's words; a deleted folder's files move up one level |
| 113 | `FileExplorer` 768-821, the way up 181-206, a search looks in every folder | built |
| 114 | `MoveToMenu` 824-836; dragging 840-883 | Move to is built, as a sheet. **Dragging is not**, nor moving a folder: the Swift has no menu for that either |

- Empty folders are kept in memory alone until something goes in, and are gone at lock, as in the Swift (AppModel.swift 2422-2429).
- STAND-INS: Rename, Delete and Move to are icons on the row and a sheet; in the Swift they are in the row's right-click menu, and a swipe (`system`).

## Health (208-211), HealthViews.swift

| Row | Swift | Here |
|---|---|---|
| 208 | the Mac's page 168-250, Reused and Weak opened 452-472, a login's lines 357-389, the logins with its password 393-411 | built |
| 209 | 195-216 | built, with Retire beside each |
| 210 | `ChangePasswordButton` 97-114 | built: the login's page is asked of the system (`app.host`), and a refusal is shown. The layer that opens it on the Mac is still to come |
| 211 | BreachCheck.swift, Settings 475-487 | not begun: a request to Have I Been Pwned |

- The report is made beside the window after each change of the entries, one at a time. An older report is never shown for a newer vault: a login's page says nothing until the new one is there.
- The time to change them is 4 minutes a login by hand and 2 with an agent (HealthModel.swift 145-146).
- Left out: "Let an agent change them" (222-245). It is the agents' (rows 198 on), group D.
- A page draws at most 200 logins; the Swift draws them all.

## Passkeys (86-88)

- 88: VaultViews.swift 984-1006 and 1086-1094. Built: "Passkey stored" on the login it belongs to, the question, the removal, the mark in the list.
- 86 and 87 are the AutoFill extension's, another program: no screen of this app.

## Activity (212), VaultViews.swift 2033-2053

- The page shows the last 100 events, the core's lines and a member's asks (LoginAsks.swift 644-656), each with its device and time.
- **In part:** what is done in this app is not written into the activity yet, nor what was done while locked (`ActivityBox`). Times are in UTC until the system's time zone is joined.
- It opens by `.Items { msg: .Page { page: .Activity } }`. Its row belongs in Settings (group D).

## Passwords (72-74), VaultViews.swift 1240-1500

- 74 in part: the strength of what the generator makes is told, now in the person's language too. The Swift tells no strength of a typed password outside Health.
- The generator's choice is kept until the app ends; the Swift keeps it across launches (1269-1273).

## Looks

- Taken from the Swift by line: colours (`look.blood`), the sheet widths (360), the ten bullets, the ring, the texts.
- **Not from the Swift, because it does not say:** row heights (38, 46), the inset and the corners of a section. They are what the system's grouped form gives, so they need the Mac's reference pictures.
- Layout tests run at the six sizes of `app.walk.SIZES`: nothing cut off at the sides, the column at most 640 points and in the middle, the sheet inside the window. They do not yet compare with numbers measured on a Mac.

## Screen readers and keys

- Mended: the pop-up button "Network, Visa"; Return for Save, Import and Done; the folders of Move to as menu items; Passwords and Files as radio buttons; a QR code as an image, on every screen.
- 16 faults are left on our screens (`a11y.sh <ws> faults`). 12 are the shared fields and buttons, session A's (`fields.blood`, `look.button`). One is the text of a key of several lines, which with its two fields waits for the toolkit's editor.

## Waiting for others

| What | Rows | From |
|---|---|---|
| Open a link in the notes | 109, 69 | `system` |
| Right-click menu; a drag inside the window; a drop on it | 104, 111, 114 | `system` |
| An otpauth link opened on the Mac | 83 | `system` |
| Camera view | 76, 84, 93 | `shell` |
| An image from the state into the window (`Window.upload_image`) | 98, 101, 106 | the first screens session |
| Image decoding, Photos, Continuity Camera | 98, 101, 105, 106, 110 | `shell` |
| The text view for notes, in a slot | 107-110 | `system` |
| Row "Activity" in Settings | 212 | group D |
