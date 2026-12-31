# The shots for the guides

For whoever has the screen: the Mac agents through the coordinating session's queue, and the Linux, Windows and Android sessions. The list of errands is
`guides.md`; the numbers are its rows. **The steps are from memory. Where the screen differs, the screen is right: take what is there and write what differs.**

## For every shot

- **A clean test account of the system**, no iCloud or Google account signed in, test vaults alone, invented logins (`ada`, `northbank.example`). Nothing of the owner's.
- **Crop out** names, pictures and mail addresses, System Settings' search field and the account at the top of its sidebar, the browser's profile picture, bookmarks, other extensions, the Dock, the menu bar's right half.
- The window at its default size, full resolution (2x), **PNG, uncropped into the RESULTS folder only if nothing of the above is in it**; else cropped to the box named here. No ring, no arrow: the app draws them.
- Light AND dark: the same window, the same place, nothing moved between. System language English. Pointer not in the picture (`screencapture -o -l <window id>`).
- With each: file name `<row>-<step>-<light|dark>.png`, the system's version, the browser's version, and **the box of the thing to click in pixels, x y w h**, from the picture's top left.
- A step that asks for Touch ID or the account's password is not shown and not needed.
- Whatever a step turned on is turned off again; an extension that was loaded is removed.

## Mac, in this order

Vulti Blood installed as the queue's own test build, **one made with `--links`** (`mac/ui-shell/bundle.sh`): without it macOS does not list it for M1.

| File | Window and state | Crop | To click |
|---|---|---|---|
| M1-1 | System Settings, General, AutoFill & Passwords, opened by our own row "Safari and apps". Scrolled so that "Set Up Codes In" is seen | the page right of the sidebar, from its heading to 40 points under the row | the pop-up at "Set Up Codes In" |
| M1-2 | the same, that pop-up open, Vulti Blood in it | the pop-up and its row | "Vulti Blood" |
| M2-1 | the same page, Vulti Blood off | from the heading "AutoFill from" to the last app | Vulti Blood's switch |
| M2-2 | the same, on | the same box | nothing: how it looks when done |
| M3b-1 | Brave, `brave://extensions` by our "Open Extensions", Developer mode off, no extension there | the page's upper 300 points, whole width | the switch "Developer mode" |
| M3b-2 | Developer mode on | the same | "Load unpacked" |
| M3b-3 | the file dialog after it, the folder "Vulti Extension" selected, as our "Show Folder" gives it. **The path bar and sidebar show the account's name: crop** | the list's part with the folder, and the buttons | "Select" |
| M3b-4 | the page with our extension; the puzzle piece pressed, its list open | the list and the toolbar over it | the pin beside Vulti |
| M3b-5 | the toolbar with Vulti pinned | 300 points of the toolbar's right end | nothing: done |
| M3c-1 to -5 | the same five in Chrome | | |
| M5-1 | Safari's Settings, Extensions, by our "Open Safari Settings"; Vulti not ticked | the window | Vulti's tick box |
| M5-2 | Vulti ticked and chosen | the right side | "Edit Websites…" |
| M5-3 | Websites, Vulti in the list, the pop-up "For other websites" open | the lower half | "Allow" |
| M6-1 | Passwords, with three invented logins, the menu File open | the menu | "Export to App…" or its name there |
| M6-2 | what comes next, Vulti Blood in the list of apps | the box | Vulti Blood |
| M6-3 | Passwords, the menu File | the menu | "Export All Passwords to File…" or its name there |

**Also wanted, one line each:** does M1's page open from our row at that place, or only the pane? Is Vulti listed under "Set Up Codes In" with the build without `--links`? Does M6-1 exist on this macOS, and does Vulti stand in its list?

## iPhone

| File | Screen and state | Crop | To tap |
|---|---|---|---|
| I1-1 | Settings, General, AutoFill & Passwords, by our own row; Vulti Blood off | without the status bar | its switch |
| I2-1 | the same, "Set Up Codes In" in sight | the same | that row |
| I2-2 | its list | the same | Vulti Blood |

## Linux, Windows, Android: their own sessions

| File | Screen and state | To click |
|---|---|---|
| L1-1 to -6 | Chromium or Brave, a new profile: the address typed; Developer mode; "Load unpacked"; the dialog; the pin; done | as M3b, and the address field first |
| W1-1, -2 | Windows Settings, Accounts, Sign-in options: the list; "PIN (Windows Hello)" opened. Wants a PC, not the workflow's machine | the row, then "Set up" |
| W2-1 to -5 | Edge, `edge://extensions` | as M3b |
| A1-1 | Android's question or list after our row "AutoFill", Vulti Blood in it | Vulti Blood |
| A2-1 | the passkeys' page, on Android 14 or later, after the row is pressed again | Vulti Blood |
| A3-1, -2 | Chrome, Settings, Autofill services | "Autofill using another service"; then the restart's button |

The other apps of row M7 (1Password, Bitwarden and so on) want an account at each: **not asked for.** Their steps are told in words, unless the owner wants accounts made.
