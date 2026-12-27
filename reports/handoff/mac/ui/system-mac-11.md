# Main for the next bundle: the site page, Lock with a full disk, the Mac's words, a new bundle (queue entry 100)

2026-12-28, 00:11 to 01:05 +04, the Mac session. Apple silicon, macOS 26.6. vulti-blood main `42f902fa`, toolkit `93b6799b` (the pin in `workspace.sh`), the fork's Blood 0.0.23. Builds at `nice -n 19`, 4 jobs; nothing had to be mended to build. Checked in a renamed scratch copy ("Vulti Blood Site") with made-up vaults. Not committed.
Main moved to `865f1765` meanwhile; nothing in `blood/ui_app`, `blood/ui_shell` or `mac/ui-shell` changed.

## Outcome

- **The site's page does not crash**: 10 of 10 with 4 accounts, 10 of 10 with 2, each under its letter. The box is as wide as the Swift app's. The page is still two plain lines a row, without the Swift page's head, discs and dates.
- **Disk full: Lock works, at once** (0.02 to 0.03 s, 5 of 5; by idle 2 of 2). The vault stays whole. **The edit is lost**; the app had said "Error / not written" at Save, and says nothing at Lock.
- **Disk that does not answer: Lock comes over the save after 2.2 to 2.9 s** (6 of 6). **FAULT: if the save was stuck before the vault's own file, the edit is lost without a word** (4 of 4), though the disk answers later. The vault stays whole.
- **No English text moved** on the locked home, the list, Settings and 7 help sheets.
- **`Exchange.swift` compiles**, no warning.
- **The key page's gallery fills by itself**: full in the first picture taken, within about 0.4 s of the press, 3 of 3.
- **The owner's bundle is made, signed and not started.**

## 1. The site's page

A vault of 83 entries; letter Q (one site, 4 accounts), then letter H (2 accounts). Points, the same in light and dark, from window-only pictures (`site-measures.txt`).

| | Swift (`site-accounts`) | Blood |
|---|---|---|
| Box, x and width | 98, 704 (small window 20, 420) | the same |
| First box from the top | 158, under a head with a disc and "2 accounts" | 88, no head |
| Boxes | two: Recent, All | one |
| Row | 62 high: disc, account name, dates | 51, and 1 for the line: site, account name |
| Line between rows | none to see (one row a box) | 1 pt, from 10 inside the box |
| Corner, straight top edge begins | 13 to 14.5 in | 8.5 in (radius 10) |
| Arrow | 5.5 x 9, ends 10.5 from the box's edge, #B6B3B0 / #514E4B | 5 x 7.5, ends 14 from it, #675D51 / #B5A99A |
| Box colour, light / dark | #F6F1EE / #181410 | #F6F1ED / #191511 |

The reference has 2 accounts, in two boxes of one row each. That the old build crashes the same way was not tried here.

## 2. Lock with the disk full

A disk image of 24 MB with the test folder on it, filled until not one byte more went in. The "locked after" times are from the press to the locked home.

| | Runs | Locked after | The edit, once there was room |
|---|---:|---|---|
| Edit a login, Save, "Error / not written", OK, Cancel, Lock | 2 (HFS+, APFS) | 0.02 s | lost |
| Retire, the same error, Lock | 3 (2 HFS+, 1 APFS) | 0.03 s | lost |
| Idle, a form open and not saved | 1 | at the next 30 s look | lost |
| Idle, with the error still up | 1 | at the next 30 s look | lost |

- No file changed while the disk was full. Each time the vault opened again, in the app and in a second program (19 entries, no error), and in the 2 edit runs a new save went in.
- After OK the form still has what was typed. **After Cancel the login's page shows the new name though the disk does not have it.** If room comes before a Lock, the next change of anything writes it too (1 of 1). If Lock comes first it is gone, and the locked home does not say so.
- Lock is not to be pressed while a form or the error is over the list; idle comes over both.
- **Idle:** my library moved the program's clock of its last input on by 901 s. 15 minutes were not waited out.

**The 3 seconds** need a disk that is slow, not full. My library held one rename of the save for 9 s, and Lock was pressed 0.4 s after Retire.

| Held at | Runs | Locked after | The edit |
|---|---:|---|---|
| `activity.bin` (written first) | 3 | 2.3 to 2.6 s | **lost** |
| `roster.json` (second) | 1 | 2.9 s | **lost** |
| the slot | 1 | 2.9 s | saved |
| `main.log` | 1 | 2.2 s | saved |

Held before the slot, the save stops once it is let go: at most the roster follows, no slot (`disk-slow.txt`). `work.blood` says "What is not written then is Recent alone": not so here. The cause was not looked for; my guess is that Lock lets go of the device's key, which the save still needs. The times are under 3 s because the app counts whole seconds.

## 3. The Mac's words

The app of entry 97's run (main `274ccd4a`) and this one, the same vault, the same steps, every accessible text written down: **no difference** (`words-en.txt`). The 7 sheets: How Vulti works, While locked, Unlocking, Filling in browsers, Your vault, Vulti in Chrome…, Replacing a device. In the source no text given to the word book went; 11 came. Not opened: the sheets Importing, Decoy, Sharing. Words drawn inside the sheets' pictures are not in the lists. Entry 97's own lists are German and Japanese; those languages were not run.

## 4. `Exchange.swift`

`workspace.sh` ends with 0 and prints nothing from the Swift compiler; `libvulti_keys.a` is 61,880 bytes and holds `VultiExchange`. `--exports` was not used: the bundle has no `NSUserActivityTypes`.

## 5. The gallery

A new made-up vault, its code page, Next, then no input. All 30 pictures wholly in sight were there in the first picture of the window, which was begun 0.01 s after the press and done by about 0.4 s. The other 18 are below the window's edge and were not looked at.

## 6. The owner's bundle

| | |
|---|---|
| Path | `SCRATCH/e101/owner/Vulti Blood Screens.app` |
| From | main `42f902fa`, toolkit `93b6799b`, no patch, no `--links`, no `--exports` |
| Signature | `org.vulti.blood.screens`, team 243DQ8379V, hardened runtime, whole; the same certificate as before |
| Size | 16,883,503 bytes in 8 files; the program 15,958,624 |
| Info.plist | the same as entry 90's |
| Names of the released app, in the three programs and Info.plist | 0 |
| `_vulti._tcp` | 0 |

Made with `--words` and the two helpers, as entry 90's was. Not started; Launch Services does not know it.

## What stays, and what was not run

- Left: SCRATCH/e101 (the bundle, both clones, logs, test vaults). The disk image is detached and deleted; my copies' settings, caches and support folders are deleted; no keychain item under the copy's name.
- My windows opened behind the others, without taking the keyboard. No macOS question was seen by the scripts. The general clipboard was not touched. The owner's running copy was still running at the end.
- Not run: Lock as the Mac sleeps; idle over a save that is stuck (in that run the save was done before idle came); a disk that never answers; a real 15 minutes; the old build's crash; `sysprobe check`.
- Two early runs are left out: a script looked for a row that was out of sight, and one pressed Lock under an open form.

`system-mac-11/`: the measures, the disk runs, the words, the bundle's checks, two pictures of the site's page and one of the error, the scripts, the changes to entry 86's library and to the scratch copy.
