# Drag and drop with the mended toolkit `a350b25c` (queue entry 79, to 77)

2026-12-27, 17:10 to 17:40 +04, the Mac session. Apple silicon, macOS 26.6. vulti-blood main `dc1a95b9`, toolkit `a350b25c`, a new worktree, unedited. The app: the fork's Blood 0.0.23 (`#a6b7e1c4`); the probe: upstream's
(`#219fa5d2`). Builds at `nice -n 19`, 4 jobs. No timings. Not committed.

## Outcome

- **Three of the four mends work here, each shown beside the old toolkit failing.** Fault 4 was not a fault on this macOS.
- **The mend for fault 3 brings a new fault: files let go over an open sheet look accepted and are lost.** In the app with Settings open: 10 of 10 said "taken", 0 files added. The old toolkit sent them back.
- **`sysprobe check`: 70 ok, 2 failed, three times** (72 expected). One is that new fault. The other fails with the old toolkit today too.
- **The owner's bundle is made, signed and not started.** It has the new fault in it.
- Everything compiled; nothing had to be mended to build. No permission or Touch ID question was seen.
- **No real drag was made.** The script stands in for the mouse and for AppKit's side of a drag, so the tries by hand below still count.

## The four faults, by script

A small library loaded into my own copy of the program (`system-mac-8/dragkit.m`) gives its window mouse events and drags. "Old" is toolkit `d07d9792`; the old app is also of an older main, `ba87df64`.

| Fault | Tried | Old | New |
|---|---|---:|---:|
| 1, a quick pull in the Files list, a file onto a folder | slowly | 10 of 10 | 10 of 10 |
| | pressed, then motion and release together | **0 of 10** | 10 of 10 |
| | all three together | **0 of 10** | 10 of 10 |
| 2, a drag out, in the probe (a file, a picture) | press alone | 20 of 20 | 20 of 20 |
| | other events right behind the press | **0 of 20** | 20 of 20 |
| 3, two files let go over the app's list | after 0.6 s | 10 of 10 | 10 of 10 |
| | at once | **0 of 10** | 10 of 10 |
| 4, which view AppKit asks under the probe's sheet | its own search | the page | the layer, which hands on |

- **1** shows only in the app: the probe's chip says what it carries at the press, so there the old toolkit passes too, 30 of 30.
- **2:** the script tells the program that the button is held and stops just before the real drag session. It shows that the toolkit asks for one, with the press as its event. The app has no drag out yet (row 127).
- **3** also once each on the locked home (2 files kept for the next unlock) and with the picture key on "Open with your key" (read).
- **4:** the old toolkit's page was asked although the layer lay over it, so AppKit looks past a view that takes no drags. The app's backup banner was up during all 20 drops on the list; it is part of the page.

## The new fault

**What is seen:** after one drop in a window, the next drag over a place that takes nothing gets "yes" for as long as it stays there (13 answers of 13), and the drop is accepted and goes nowhere. Probe: 10 of 10. App, Settings open: 10 of 10.

**Why** (`send_drop_verdict`, `pkg/ui/app/system.blood`): the last "over" and the drop come in one turn. The answer is first forgotten, as it should be, and then set to "no" again by that same "over". The next drag's "no" is then
taken for already said and not sent, and the Mac's side keeps its first "yes".

**A mend, tried in scratch only:** `system-mac-8/mend-verdict.diff`, 4 lines. With it:

| | As it is | Mended |
|---|---:|---:|
| `sysprobe check` | 70 of 72 | 71 of 72 |
| held 0.6 s over Settings, sent back | 0 of 5 | **5 of 5** |
| let go at once over Settings, sent back | 0 of 5 | 0 of 5 |
| pulls and drops of the table above, in the app | 50 of 50 | 50 of 50 |

The third line stays by design: until Blood has answered, the answer is yes. A file thrown at an open sheet still vanishes without a word. The app could say so; the toolkit cannot take the yes back.

**Not shown:** that a real drag gives its last "over" and its drop in one turn. By hand, step 5 below tells.

## The probe

| | Got |
|---|---|
| `check`, twice | 70 ok, 2 failed, exit 1 |
| `check ask=1`, once | did not crash; 70 ok, the same 2 failed. "the page alone": `UiMetalView`; "under a sheet": `UiOverlayMetalView` |
| `check` of the old probe, for comparison | 69 ok, 1 failed |
| The toolkit's tests (`system`, `system_host`, `window_host`, `mac_shell`) | 108 of 108 |

- **"sheet: its layer hands files on, and where no view takes them they are refused"** is the new fault.
- **"alert: Return presses its only button"**: the old probe, 70 of 70 this afternoon, now fails it too. The probe was not the active program and its alert had no keyboard, so most likely it is the Mac's state, not the toolkit.

## Also seen

**A click on a file's row opens nothing** (fault 7 of `system-drags.md`), tried once. `system-row-click.patch` is not in main.

## The owner's bundle

| | |
|---|---|
| Path | `SCRATCH/e79/owner/Vulti Blood Screens.app` |
| From | main `dc1a95b9`, toolkit `a350b25c`, no patch |
| Signature | `org.vulti.blood.screens`, team 243DQ8379V, hardened runtime, whole; the same certificate as entry 37's |
| Group | `243DQ8379V.org.vulti.blood.screens.shared` |
| Size | 17,554,848 bytes; the program 15,552,864, with `vulti-mcp` and `vulti-native-host` |
| Differs from entry 37's Info.plist | one more Bonjour type, the tests' `_vbuitest._tcp` |
| Names of the released app (ids, group, team, host, folders) | 0 |
| `_vulti._tcp` | 0 |
| Links claimed | none |

It was not started, and Launch Services does not know it.

## Needs a hand

**First quit the "Vulti Blood Screens" that is open now.** While it runs, the new one only brings the old one to the front, and the old one would be tested. The new one uses the same folder and test vault; that it opens
that vault was not tried. Made-up files only. Ten tries each; count works, nothing, wrong.

1. In Files, drag a file onto a folder: slowly, then with a quick pull.
2. Drag two files from Finder onto the list: slowly, then thrown.
3. The same onto the locked home, and once with the window behind Finder's.
4. Drag the key's picture onto "Open with your key", and a code's picture onto Scan.
5. **Drop a file on the list, then open Settings and drag another over it.** Is there a plus at the pointer? Let go: does it fly back, or vanish?
6. Right after launch, right after unlocking, and from a second screen, if there is one: number 2 again.
7. A file onto the Dock icon.
8. In the probe, `SCRATCH/e79/sys/sysprobe` with no argument: "Drag a file out of here" and "Or a picture" to the desktop, slowly and with a quick pull, also right after a click.

Dragging the key or a code out of the app cannot be tried: it is not built (`system-drag-out.patch`).

## What stays, and what was not run

- My copies "Vulti Blood Drag" and "Vulti Blood Look" had names of their own, no network and test folders. Their folders and settings are deleted; no keychain item under their names. Left: `SCRATCH/e79`, the worktree `ui-system-a350`, macOS's cache for "Look" and its group folder from this afternoon.
- The five `check` runs (17:14 to 17:17, 17:28) opened windows in front while the other agent was measuring. Between 17:18 and 17:38 my other windows were ordered to the front without taking the keyboard. Its runs in those minutes may be worth a look.
- Not run: anything from Finder, the Dock, a second screen, the released app for comparison, a sync during a drag (fault 5), a drop on Scan.

`system-mac-8/`: whole outputs of `check`, counts and steps of the scripted drags, the library, the two diffs, the bundle's checks. SCRATCH, DEV and HOME stand for local paths; SCRATCH is `mac3` in the lead agent's scratch folder.
