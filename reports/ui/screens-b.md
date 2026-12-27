# Group B: passwords, codes, passkeys, items, files, notes, folders, health, activity

48 rows of `screens-plan.md` (72 to 114 and 208 to 212). Swift read at vultisig/vulti `3f6bfc16`; line numbers are of that commit.
**Everything here ran on Linux with no window. Nothing has been seen drawn, and nothing has run on a Mac.** Test vaults only.

## State

| Section | Rows | Built | In part | Not begun | |
|---|---|---|---|---|---|
| Passwords and generator | 72-74 | 3 | 0 | 0 |
| One-time codes | 75-85 | 11 | 0 | 0 |
| Passkeys | 86-88 | 3 | 0 | 0 | 86 and 87 are group D's and `shell`'s, in the AutoFill extension |
| Cards, IDs, Wi-Fi, secrets | 89-98 | 10 | 0 | 0 |
| Files, pictures, notes | 99-111 | 13 | 0 | 0 | 104 and 107-111 are group D's |
| Folders | 112-114 | 3 | 0 | 0 |
| Health report | 208-211 | 4 | 0 | 0 | 211 is group D's |
| Activity | 212 | 1 | 0 | 0 |
| **All** | **48** | **48** | **0** | **0** | |

Each row is reached from the list and the locked home by pressing and typing alone (`tests/reach_tests.blood`); before 2026-12-27 some tests sent the message themselves, which hid that 95 had no way in (it has one since 9585768a).

"Built": it works in the tests below. It does not say that it looks as the Swift does; see "Looks".
Of the 42, group D and `shell` built five (86, 87, 104, 211, the dragging of 114), and D the date field of 91. 10 were built by the first screens session (72, 73, 75, 77, 78, 89, 95, 96, 97 and 208). Rows 89, 95, 96, 97 and 208 are made anew here.

## What was run

| | |
|---|---|
| Our tests | 98 of 98: `tests/items_model_tests.blood` 11, `tests/items_tests.blood` 16, `tests/files_tests.blood` 17, `tests/import_codes_tests.blood` 5, `tests/scan_tests.blood` 7, `tests/photos_tests.blood` 5, `tests/activity_tests.blood` 3, `tests/add_code_tests.blood` 4, `tests/pictures_tests.blood` 5, `tests/pieces_tests.blood` 9, `tests/asks_tests.blood` 7, `tests/camera_tests.blood` 6, `tests/get_held_tests.blood` 2, `tests/frames_b_tests.blood` 1 |
| All fast tests of the app | all, by `push.sh`, on what was pushed |
| Broken copies, `tests/items_broken.sh` | 170 of 170 caught, each when it was written, on toolkits `969c6db7`, `d494b014` and `1d917b63`. One was dropped earlier: a sheet too wide for the window, which the shared sheet now prevents by itself |
| `words.py` | none of ours is in no table |

Three broken copies of the items were missed at first; the tests now look for what they break.
`walk.sh`: 489 good, 0 not. `pair.sh`: 185 good, 0 not.
The two tests with the tag `slow` pass, but the picture key's takes longer than its limit of 90 seconds here.

## Cards, IDs, Wi-Fi and secrets (89-98), ItemViews.swift

| Row | Swift | Here |
|---|---|---|
| 89 | `ItemForm` 93-615 | built; the network is told by the number unless chosen, "—" is none |
| 90, 92 | `scan`, `read` and what they fill in 476-539, CardScan.swift, ItemScan.swift 54-109 | built, on a stand-in for the panel and for what the Mac reads in a photo: the number, name and expiry of a card; an ID by its barcode, its lines for machines or its print. The photo is kept with the item (98) |
| 91 | `dateRow` 404-441 | built: the Mac's own date field (group D), and where there is none one that is typed, or turned by day, month and year; it begins at today |
| 93 | `WifiScanSheet` 620-669, `scannedWifi` 541-552 | built: held up to the camera, or from a chosen picture (see the next section) |
| 94 | `WifiQRSheet` 956-981 | built. A reader is told the network's name, never the code |
| 95 | tabs 289-308, "Reveal to edit" 376 | built; SSH key as a third tab. Making an SSH key in the Mac or for two devices is group D's |
| 96 | `ItemDetail` 687-833, `ItemValueRow` 897-952, card numbers 889-895 | built: numbers in groups, dates as they are read, unknown fields masked |
| 97 | 821-831 | built; the question says what goes |
| 98 | `photosRow` 442-474, the page 745-759, `ScanPhotos` and `saveItem` in ItemScan.swift 113-175 | built: the scanned photo is kept, four at most, made plain, sealed in "Scans", taken off, and deleted with its item. Its picture is the tile, cut to four by three; pressed, it opens the gallery |

- **A key of several lines is in the toolkit's secret store**, up to 1 MiB: edited in its secret editor, copied by its guarded copy (session A, 4f7bd595), and shown on its page out of the store (`secret_lines`). It is not in the tree nor in any text of ours that is not wiped. Revealed, a screen reader reads it out, as in the Swift. That the clipboard is cleared is proven by the toolkit's own tests, not on a Mac here.
- **Three things differ from the version before:** a stored private key is hidden in the form until asked for (it was shown at once); a date that is no day cannot be saved, unless it was stored so; a name that an older version gave a card goes at the next save, as in the Swift.
- One small difference from the Swift: it hides a new key as soon as the first letter is typed. Here only a key that was there when the form opened is hidden.
- "Show in decoy", "Shared" and the last use are not on the page yet: groups C and D have those models.

## Codes from a picture (76, 84), VaultViews.swift 1385-1420 and ImportViews.swift 256-340

- **Built, with the camera's sheet** (`screens/camera.blood`; QRScanner.swift, `TotpScanSheet` VaultViews.swift 1740-1796, `CodeScanSheet` ImportViews.swift 261-330, and `WifiScanSheet` for row 93): the picture 420 by 315, smaller by the same measure in a
  smaller window; "Choose image" beside it; "not allowed" with the way to the settings, "No camera found.", and the note over a passkey sign-in code. Tested with cameras that have nothing behind them, compiled for the Mac, **never run with a camera.**
- No camera is left running: Cancel, Esc, Lock, a closed window, a form that is gone, and one that comes after its sheet was closed. Its view is taken out of the window first.
- **Transfer codes go on one after another**; a code held still is taken once. The Swift's reader stops at the first (`delivered` in QRScanner.swift is never set back), so on the Mac its sheet reads one code for each opening.
- The note over a passkey sign-in code stands above the picture, which is smaller meanwhile (in the Swift it lies on it), and the picture is away while an ask or an alert is up: the toolkit lays the Mac's views over all that is drawn.
- "No code in that image" is said in the sheet, in red; in the Swift it is an alert over it.
- For other pages: a case of `app.For`, `eye_open` and `eye_close`, `draw_eye`, a line in `eye_code`.
- A setup code fills an empty site and username, as in the Swift; the typed setup key now does that too.
- A picture that comes after its form was closed, or for another form, fills nothing.

## Codes whose halves lie on two devices (79-81), CodePieces in AutoSync.swift 2843-3683, RootView.swift 1668-1737 and 1937-2053, AppModel.swift 503-535 and 724-801

- Built, over automatic sync and links between a vault's own devices, two made-up devices in one test: Get while locked sends this device's half (one login's at once; of several, the one that is opened). The other device shows "site, username, 2FA" over any screen;
  Show code joins the halves with the core's `totp_join` and the code shows on both. Share fills a field that waits there (the browser, the AutoFill sheet) and closes; closing declines. A card's CVV goes the same way.
- **The locked store had no code of a login whose code needs two devices** (the core keeps a whole one out of it); now it has this device's half (the core's `code_pieces`, as UnlockedDevice.swift 161). A locked device alone gives no code: tested. A code kept on
  one device is whole there.
- The halves are in memory alone and outlive a Lock, as in the Swift. A code that was joined goes from the sheet at Lock; in the Swift it stays until the sheet is closed.
- Esc closes the sheet always; in the Swift only while a field waits there.
- A phone's AutoFill sheet, whose app sleeps, comes with its half as its first word: it is taken, and kept two minutes for the code. This was tested without its other end.
- Not yet: the half that goes out when the browser saves a code into an open vault (BrowserService.swift 314), and the co-signer's half (`askCosigner`).

## A member asks for a code (82), CodeAsks.swift, RootView.swift 1801-1932, AppModel.swift 803-883

- Built, over the sessions of automatic sync, both sides in one test, the owner's device open and locked: the rules (core/code_asks.blood: a login shared with a code alone, one ask at a time for each, ten an hour, two minutes), the owner's sheet, what goes
  between the owner's own devices, `code_given` in the activity; the member's row with Ask for code, its owner's name and the code it got, and the browser's `code-ask`.
- A locked device of the owner's keeps the session until the ask is answered, and gives no file. Nothing that is for a vault's own devices goes to a member, or to the person who shares.

## A setup link (83), CodeLinkViews.swift and AppModel.swift 2807-2838

- Built: an otpauth link opened with Vulti asks which login its code goes to, with those that look like it first, or a new login. While the vault is locked it waits in memory; while another sheet is open it waits until that is closed, so
  that nothing typed is lost (the Swift puts its sheet over it). A link longer than 8 KB is not read. The scheme is the bundle's to register (`CFBundleURLTypes`): a Mac step.

## Codes from a file (85), ImportViews.swift 111-256

- Built, on a stand-in for the panel: an Aegis or 2FAS export or a text file of otpauth:// links is read and placed beside the window; a code that fits several logins is asked; all are saved at once.
- At Import the codes are placed anew, as the vault may have changed. Two codes put on one login by hand: the second makes a new login (the Swift saves the second over the first).
- STAND-IN: the logins to choose from open under the row (a pop-up menu in the Swift). The sheet draws 300 codes at most and imports all.

## Files (99-103), FileViews.swift and BlobStore.swift

| Row | Swift | Here |
|---|---|---|
| 99 | the + menu VaultViews.swift 133-157, `FileForm` 11-87, `VaultFiles.seal` in BlobStore.swift | built, on a stand-in for the panel. Sealed beside the window, into the folder that is open |
| 100 | `pickedFile`, AppModel.swift 2475-2497 | built: 16 MB is taken, one byte more is not read and is told |
| 101 | `FileDetail` 89-205, `FilePeek` 207-317, `preview` and `clearPreviews` AppModel.swift 3119-3139 | built: Export, Open in Quick Look, and the preview of a text, an image or a PDF's first page |
| 102 | 129-136, `isHere` AppModel.swift 3103 | built: the page says "Not on this device yet" and offers nothing; when the file comes from another device it changes by itself |
| 103 | `FileForm` 11-87, `edited` in BlobStore.swift, Delete 144-170 | built: the label and the notes change and nothing else; a deleted file's blob leaves this device (VaultOps.swift 106) |
| 105 | + menu, `PhotoSources`, `addPhotos` AppModel.swift 2885-2915, `ImportFromDevicesCommands` VultiMacApp.swift 56 | built: a file, Choose from Photos (one opens the form, several are saved at once), and File > Import from iPhone or iPad. That menu is macOS' own, filled while the vault is open; a photo that comes while a sheet is up waits until it is closed, so that nothing typed is lost. Its title is in English in every language until a Mac says how macOS writes it |
| 106 | `PhotoGallery`, PhotoViews.swift 441-560 | built: arrows, Left, Right, Esc, "Front" and "Back" of two |

- What was picked, the opened file and its first lines are wiped at Cancel, Back and Lock. **The lines of the preview are drawn as plain text**, as in the Swift: the toolkit's own buffers of a drawn text are not wiped.
- **A save the disk refuses is in the open vault already** (its log has the entry). The form then goes on as an edit of that entry, for files, items and their photos, so that another try makes no second one and no blob goes that an entry names. The Swift makes a second one.
- A file that is locked away while it is sealed can leave one blob that nothing names, as in the Swift.
- **The decrypted copy for Quick Look** lies in a folder of ours alone (0700) in the app's temporary folder. It goes when Quick Look closes, at Lock, at the app's end, and at the first turn after a start.
  One that cannot be deleted is told and tried again. It is written on the drawing thread (16 MB at most), so that none can be written after a Lock. Back does not close Quick Look, as it does in the Swift.
  The Mac's layer needs two lines: `app.host.Now.LookCopy` and `LookGone`, over `app.looks` with `NSTemporaryDirectory`.
- What kind a file is (its MIME type) comes from a table of 30 endings, a STAND-IN for the Mac's own (AppModel.swift 2488).
- **Pictures** are opened beside the window and turned into pixels by the system (`Pixels`, `Page`). The pixels are wiped once the window has its copy; the window's copies go at the list and at Lock. Whether the graphics memory is cleared is not known.
- "{0} photos added" is said on the locked home alone, as in the Swift (`model.notice` is drawn at RootView.swift 876 and nowhere else). While a picture is read the gallery shows a sign, not a turning wheel.
- "Shared" and the last use are not on the page yet, as for the items.

## Folders (112-114), VaultViews.swift

| Row | Swift | Here |
|---|---|---|
| 112 | New Folder 146, sheet 885-933 (360 by 180 at least, 921), Rename and Delete in the row's menu 816-819, question 98-109 and 636-645 | all three; a name that is taken is refused with the Swift's words; a deleted folder's files move up one level |
| 113 | `FileExplorer` 768-821, the way up 181-206, a search looks in every folder | built |
| 114 | `MoveToMenu` 824-836; dragging 840-883 | built: Move to, as a sheet, and dragging (group D). A folder is not moved: the Swift has no menu for that either |

- Empty folders are kept in memory alone until something goes in, and are gone at lock, as in the Swift (AppModel.swift 2422-2429).
- Rename, Delete and Move to are in the row's own menu (group D), as in the Swift; the swipe is not there.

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
- **What is done while locked** is group D's (`core/lockbox.blood`): the box, always of one size and sealed to the vault, and what an unlock takes out of it. Added here: a copy of what Get found, which goes to Recent; an unlock with another
  device, with its name; and the decoy's part. The decoy has as many records as the vault and sees only the lookups of logins it shows (VaultOps.swift 40-75). It is kept only when the events or an entry it shows changed; then a save takes 1 ms longer (12 against 11, 300 logins).
- A device added is noted, on the device that adds and on the others.
- "Decoy now shows N logins" is written since the decoy's switch is there (138, 139; `tests/decoy_tests.blood`). A device's keys pinned anew are noted by group C.
- The locked home puts the login first that was used last since the lock. Each event has its day and time as the system says them, UTC where it says nothing.

## Passwords (72-74), VaultViews.swift 1240-1500

- 74 built: the strength of what the generator makes is told, now in the person's language too. The Swift tells no strength of a typed password outside Health.
- The generator's choice is kept across launches under the Swift's names (1269-1273: `generator.words`, `.digits`, `.special`), so an update keeps it. The Mac's layer needs a line each for `app.host.Now.Kept` and `Keep`: `UserDefaults`' object, or none, and `set`.

## Looks

- Taken from the Swift by line: colours (`look.blood`), the sheet widths (360), the ten bullets, the ring, the texts.
- **Not from the Swift, because it does not say:** row heights (38, 46), the inset and the corners of a section. They are what the system's grouped form gives, so they need the Mac's reference pictures.
- Layout tests run at the six sizes of `app.walk.SIZES`: nothing cut off at the sides, the column at most 640 points and in the middle, the sheet inside the window. They do not yet compare with numbers measured on a Mac.

## Beside the Mac's reference (`frames.py`)

The reference is `reports/handoff/mac/ui/reference/frames`: 21 states of ours, each in the window 900 by 652 and the smallest. `tests/frames_b_tests.blood` writes the same states here with values made up alike, `frames.py` puts them beside one another.
Measured on group A's grouped column (54b1e39c). All in points. Text widths are not compared, for they are estimates here.

**The same now:** the column (704 from 98, 420 from 20), the inset of a box's text (10), a file's and a folder's row (51), headings (from 10, 16 high), Delete in a box of its own, rows that do something (36), footers 10 under their box.
**Forms, of every group** (`fields.blood`: `plain`, `secret`, `typed_field`, `toggle`, `form`): the name at the left and what is typed at the right, in boxes 10 apart, rows of 36 with a line of 1 between, notes of three lines (68), the hints in empty fields, Generate password as the sign after the eye, a small switch (36 by 16). Tested in `tests/measures_tests.blood`.
A field that draws its own caret shows it only while it has the focus; before, all of them showed one.

**Since group A's sheet:** New Folder and Rename Folder (470 by 245), a file's form (365), Import codes and "Add code to" (545), the setup key (265).
**Rows of values:** 37.5 with a line of 1 between, text alone 36, a one-time code 50, a value of several lines 60 while it is hidden. The copy sign is 16 wide and 10 from the box's edge, the eye 20 wide and 36 from it; both are 28 high to press (the Swift's are 13 by 16 and 17.5 by 11).
**Files:** where one is, the way back and the switch of the two sides are in one box (44, in a folder 48), as in the Swift; before, they were a box and a row of their own. The switch is 53 by 24; folders are 36 high, files 51, with a line between.
All of it is tested in `tests/measures_tests.blood`, "a page's rows with values".

| What still differs | Swift app | Here | Whose |
|---|---|---|---|
| "Delete folder" | the system's alert: 260 by 138, its two buttons side by side | 260 by 168, one over the other: by the estimated width of the text; to be seen on a Mac | all alerts |
| A sheet in the smallest window (460) | 470, wider than the window | 444: 8 are kept beside it | group A, on purpose |

Contents that were missing, found this way and mended: a new item's form said nowhere what it is for (now "Card", "Edit Wi-Fi"); the setup key's sheet has the Swift's title, label and error; Import codes offers Import only once there is something to import.
Still missing on our pages: "Show in decoy" (group A's 138); "Let an agent change them" on the health page (group D); the title of a page is cut in the smallest window ("Password…") where the Swift's has the whole width.

## Screen readers and keys

- Mended: the pop-up button "Network, Visa"; Return for Save, Import and Done; the folders of Move to as menu items; Passwords and Files as radio buttons; a QR code as an image, on every screen.
- 16 faults are left on our screens (`a11y.sh <ws> faults`). All are the shared fields and buttons, session A's (`fields.blood`, `look.button`).

## Taken over from group A: 30, 36, 40, 137

| Row | Swift | Here |
|---|---|---|
| 30 | `getHeld` RootView.swift 802 and 1028-1040, `findDecoy` QuickTier.swift 372-393, its store 924-944 | built: Get held for half a second looks in a store of what the decoy shows (`quick-decoy.bin`, made with the vault's own, its retired logins in use there) and in what others share; no marks of Recent, no order of the locked uses. It asks the same question, counts for the limit and is noted as a Get. The keyboard and a screen reader have no hold, as in the Swift |
| 36 | `FoundItemView` RootView.swift 1450 and 1509-1529 | built: Show QR on the card of a network that Get found |
| 40 | `LockedDropTarget`, `receiveFiles` | was built by group D (`d_drops.blood`), with its tests |
| 137 | `makeNewKeys` EmergencyModel.swift 672-706 | group D builds it with 131 |

## What v26.7 to v26.9 changed in these rows

Read in the Swift alone, `0b8304aa` (where the released line and ours part) against `v26.9` (`fd40ba8`). Our pin `3f6bfc16` is 327 commits on
another line from the same point, so it is neither older nor newer: of our pages it alone has "No row of this file has a password" (85's neighbour,
the CSV import), the list's counts made in the core, and a card's last four digits only from eight digits on. Those would be lost by a plain move
to `v26.9`. Nothing below is built: our pages follow the pin until it moves.

**What works in another way, owed:**

| Rows | v26.9 | What Blood needs |
|---|---|---|
| 82, both sides | An ask is of one vault (its mark) and goes to that vault's owners alone; an answer over another vault's session is dropped (`CodeAsks.swift`, `mark`) | the mark in the ask, its key and the sessions: with two vaults on one device (upgrade session) |
| 82, the owner | A login on a subdomain, alone of its username on its site, is known by an ask that names the site alone (`codeLogins`, `"*." + site`) | the same second hash in what a locked device keeps, and the same match |
| 82, the owner | The ask has a Decline button; before, closing it was the only way (`MemberAskSheet`) | a button, Esc on it |
| 81, 82 | The asks for a code are one design with a bot's and SSH's: title, detail, main and quiet button (`RequestSheet`, `RequestMain`, `RequestQuiet` in HomeViews.swift), in the colour of the vault that is asked | look: after the Mac's branch |
| 86, 87 | Only the vault in front is listed with the system; the other one's list waits in the keychain (`PasskeyList.parking`) and changes over in turn, never crossed | with two vaults: `passkeys.blood` and the AutoFill library |
| 86 | A passkey that comes from a member or a bot is refused (V-04) | the check where a shared save is taken (sharing), and a test |
| 75, 96 | A copied secret is marked for clipboard managers, stays on this Mac and goes when Vulti quits (V-26) | **nothing**: the toolkit's `copy_secret` does all three |

**Words alone**, by page; each new text is shorter:

| Page | Rows | Texts |
|---|---|---|
| Health | 208-211 | the line under Reused and Weak is gone; under Not used, under the breach switch, "Breach check incomplete", under Change password, under "Same password as this login" |
| Health, "Let an agent change them" | group D's | four |
| Password form | 72-74 | "Turn off what a site does not allow…" is gone; the line under Alternate sites |
| A login's page | 88, 209 | the line under a passkey; Retire has no tooltip; past passwords have no line under them |
| Import codes | 84, 85 | the last sentence, on encrypted backups, is gone |
| Secret keys | 95 | two (in `d_ssh.blood`) |
| Activity | 212 | the line under the events no longer says how many there are |

No change in 76-80, 83, 89-94, 97-114: cards, IDs, Wi-Fi, files, photos, notes, folders.
