# Reference pictures of the Swift app, and the keys in its list (queue entries 12 and 28)

2026-12-27, 06:14 to 07:05 +04, the Mac session. macOS 26.6 (25G72), Xcode 27.2. vulti-blood main at `6d32d275`. Nobody at
the keyboard. Uncommitted. Test vaults of made-up logins only, software keys, `isolate.sb`; the test vaults are deleted.

## Outcome

- **Entry 12: 79 states, each in light and dark, at the default and the smallest window: 316 pictures**, in `reference/`.
  Of the nine wanted first, **8 are there; Add device is not**: it goes straight to the pairing code (see "Needs the owner").
- **There is no side bar.** The Mac app is one column (a `NavigationStack`), so there is no side bar width to give.
- **The Mac's list is not a `List`.** Entry 28's text says "a plain `List` of NavigationLinks"; that is the iPhone. On the Mac
  `VaultViews.swift` (`plainList`) makes a grouped `Form`. It has no selected row, ever.
- **Entry 28: Up, Down, Home, End, Page Up, Page Down and Return do nothing in the list.** No highlight, no scroll, nothing
  opens. Tab does not reach a row with this Mac's settings. A row that does have the focus opens with **Space**, not Return.
- No macOS permission question appeared.

## Things to know before using or committing the pictures

- **46.5 MB of PNG** (335 files, the 19 of the keys included). None is over 1.5 MB. That is a lot for a git repository.
- **"software key" at the top right is of the test build**, not of the real app; so is "Key storage: Software" in Settings.
- `health*` pictures show the test build's own path in the agent prompt (a scratch path, no name in it).
- `login-code*` and `keys/row-space` show a six-digit one-time code, made from a public example key and long expired.
- Alerts (`*-ask`) are see-through windows pictured alone: their grey is not what a person sees over the app.
- At the smallest window the note's format bar runs under the "software key" label.
- After the (?) beside the pills has been used once it is gone from the "ref vault" pill; the pictures are partly from before,
  partly from after.
- With the longer vault name "reference test vault" the pills row was wider than the smallest window and the list was cut off
  at both sides, the + included. Seen in the app, not in a kept picture (the kept ones have "ref vault").
- Each picture was looked at on contact sheets before it was copied here: no password, pairing code, key picture or QR.
  Two kinds taken on the way did show one (Add device's code; a made-up API key typed in the wrong field) and were deleted.

## How they were made

The probe build of attempt 3 has no command for a key, a window size or a frame, so it was **built again** in scratch from its
own patched sources, offline, with those commands added (`reference/tools/Probe-e12.swift`) and four ways to open a sheet that
has only a menu (`VaultViews.diff`). No screen is changed. Bundle id `org.vulti.blood.refshots`, so its settings are its own.

- **The Mac changed its own look during the run**: it is set to switch automatically and went from dark to light at some time
  between 06:34 and 06:54. `-AppleInterfaceStyle Dark` did not hold after that, and `-AppleInterfaceStyle Light` had not worked
  before it. The test build therefore sets its own look (`NSApp.appearance`), and the dark pictures at the smallest size, the
  dark help sheet and the setup states (all but light at the default size) were taken again. No setting was changed.
- The window was active and in front for each picture, so this build came to the front many times.
- `manifest.tsv`: state, how reached, window in points, pixels per point (2; the picture gallery 1), file.
- **One contact with the signed app:** the first launch announced itself on the local network under the signed app's Bonjour
  name (`_vultiblood._tcp`), and its log has connections refused with "not one of this device's hosts". Later launches used
  `_vbtesta._tcp`; such lines (64 in the kept logs) still came. Who connected is not known, the app itself included; each was refused.

## Measures, in points

From the accessibility frames: `measures.tsv` (a line per state and size) and `frames/` (every element). Light and dark are
the same build and layout; the frames were read from the light runs. "Header" there takes in footers, which are 14 or 28 high.

| | Default | Smallest |
|---|---:|---:|
| Main window, vault open | 900 x 652 | 460 x 652 |
| Main window, locked or in setup | 900 x 652 (as set) | 460 x 632 |
| Toolbar | 52 | 52 |
| Column: inset left and right | 98 | 20 |
| Column: width | 704 | 420 |
| Side bar | none | none |

| In the list and the pages, both sizes | |
|---|---:|
| Row with two lines (login, card, file, note) | 51 |
| Row with one line (Password health, a folder) | 36 |
| Line between two rows | 1 |
| Pills row at the top (Files: 44, in a folder 48) | 44 |
| "No backup yet" box | 70, smallest 86 |
| Section header text (A, B, Recent) | 16 |
| Box to header; header to its box | 30; 10 |
| Box to box without a header | 10 |
| Text inset inside a box | 10 |
| First box from the window's top | 72 (list just opened: 68) |
| Account row on a site's page | 62 |
| The round + | 56, 20 from the right |
| Field row on a login or card, one to the next | 38.5 |

| Sheets (the same at both window sizes) | Size |
|---|---:|
| Settings, login form, Sharing | 470 x 612 |
| Backup and export | 470 x 492 |
| Activity | 470 x 480 |
| New Folder, Rename Folder | 470 x 245 |
| Card; ID | 470 x 536; 470 x 535 |
| Wi-Fi; secret key; SSH key | 470 x 425; 470 x 542; 470 x 600 |
| Help | 400 x 560 |
| Inset, column | 20, 430 |
| Cancel and Save | 66 x 24, 8 apart, 20 from the right |
| Settings rows: one line, two lines | 36, 51 |

At the smallest window the toolbar keeps Lock; Sort, Show, Inbox and Settings go under a "more" button and Search is a button.

## Settings in force (read only)

- Fonts: system 13, small 11, label 10. Large title 26, title 22 / 17 / 15, headline 13 bold, body 13, callout 12, subheadline
  11, footnote and captions 10. Line heights in `tools/env.txt`.
- Accent colour: not set (blue, #007AFF). Highlight colour: not set (#B3D7FF light, #3F638B dark). The app's own gold covers most.
- Look: dark at the start, light at the end, switching automatically. Reduce motion, reduce transparency, increase contrast,
  differentiate without colour, VoiceOver: all off. Scroll bars: overlay. Full keyboard access: off (not set).
- Display 1728 x 1117 points, 2 pixels per point.

## Entry 28: the keys

Key events made inside the test build and put in its own queue; no System Events. The control: in the login form the same Tab
moved from field to field. Each key began with the list scrolled half way (Return at the top), 22 entries, 1,420 points to scroll.

**A. As a person finds it.** Tab four times: the focus stays on the window. So the keys go to the window. The same after a
click on a header in the list; with the cursor in Search they stay in Search, and the list does not move either.

| Key | Row highlighted | Scroll moves | Opens | Element under focus |
|---|---|---|---|---|
| Down | none | no | no | `AXWindow` "Vulti Blood" |
| Up | none | no | no | the same |
| Home | none | no | no | the same |
| End | none | no | no | the same |
| Page Up | none | no | no | the same |
| Page Down | none | no | no | the same |
| Return | none | no | no | the same |

**B. With a row given the focus** the way a screen reader does it (the element's own "set focus"). The row gets a blue ring and
the list scrolls to it.

| Key | Ring | Scroll moves | Opens | Element under focus |
|---|---|---|---|---|
| Down, Up, Home, End, Page Up, Page Down | stays on the same row | no | no | `AXButton` "larktravel.example, ada@example.com" |
| Tab | stays on the same row | no | no | the same |
| Return | stays on the same row | no | **no** | the same |
| Space | gone, the page is open | - | **yes** | - |

Pictures: `reference/keys/` (`nofocus-*`, `row-*`), light only.

**Not known:** what Tab does with "Keyboard navigation" on in System Settings. It is off here; given to this launch alone
(`-AppleKeyboardUIMode 2` and `3`) the app still saw it as off, and the setting was not touched.

## Needs the owner

- **Add device.** In the real app it asks for Touch ID; in this build, where that is cut out, the pairing code is on screen at
  once. There is no screen before the code to picture. The button in Settings is in `settings-bottom`.
- Entry 28 with "Keyboard navigation" switched on, if the answer is wanted.

## Not run

- Screens that show a code or a key: the QR code and picture key of the setup, Show share code, the Wi-Fi network's QR.
- Revealed passwords and the password generator (it shows what it makes).
- Vaults of two or three devices or with a watch, someone else's shared logins, a member's page, asks from an agent or ssh.
- "Lost your key? Use your code", Scan, the browser extension's steps, Docs, the photo gallery, breached passwords (no
  network), the open menus (+, Sort, Show), the system's open and save panels.
- The real signed app was not pictured: its window has the owner's test vault. These are its screens in the test build.
