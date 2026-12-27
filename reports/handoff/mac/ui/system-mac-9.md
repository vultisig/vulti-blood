# Files over an open sheet at `93b6799b`, the key dragged out, and a new bundle (queue entries 89 and 90)

2026-12-27, 20:00 to 21:10 +04, the Mac session. Apple silicon, macOS 26.6. vulti-blood main `183e155f` (holds `e8e542e7` and `3c213aee`), toolkit `93b6799b`, a new worktree, unedited. The app: the fork's Blood 0.0.23;
the probe: upstream's. Builds at `nice -n 19`, 4 jobs. Nothing had to be mended to build. Not committed.

## Outcome

- **`93b6799b` is GOOD.** Files let go over Settings fly back, 30 of 30, none lost, none added. A click on a file's row opens it, 5 of 5.
- **`sysprobe check`: 72 ok, 1 failed, twice** (73 expected). The one that fails is not the toolkit: plain AppKit does the same.
- **The key's picture and the code can be dragged out: 40 of 40 each, at the first try.** By script; no real drag was made.
- **A picture dropped on "Choose a picture to hide it in" is taken, 10 of 10.**
- **The one-time code's page: 2 pictures a minute, 83 MB** (it was 59 to 74, and 367 to 448 MB).
- **The owner's bundle is made, signed and not started.**
- **Open: some presses did nothing while a person was using the Mac**, with this toolkit and with the old one. See below.

## 89: files over an open sheet

| | Tried | Flew back | Lost or added |
|---|---:|---:|---:|
| over Settings, held 0.6 s | 10 | 10 | 0 |
| over Settings, let go at once | 10 | 10 | 0 |
| the two in turn, 0.3 s apart | 10 | 10 | 0 |

One drop on the list came before all of these, which is what set off the fault of `system-mac-8.md`. After Done the list took two files at once and two held, as it should.

**The check that fails**, "alert: Return presses its only button": the probe was not the active program, and says so itself ("the alert has the keyboard: 0"). The probe's new way round that (`0c1cade1`) hands Return to the alert's window.
A plain AppKit alert of one button, given Return the same way with no toolkit in the program, is not pressed either (`alert-plain-appkit.txt`): without the keyboard its button does not have Return as its key. **The probe's check wants another way.**

## 90 (1): the key dragged out

My library stands in for the mouse and for AppKit's drag session, and puts what the app gives on a pasteboard of its own. The vault was new and made up.

| A drag began, once, at the first try | The code | The picture |
|---|---:|---:|
| pressed, then moved | 10 of 10 | 10 of 10 |
| the same with other events right behind | 10 of 10 | 10 of 10 |
| press and motion together | 10 of 10 | 10 of 10 |
| slowly, in ten steps | 10 of 10 | 10 of 10 |
| let go over nothing | 3 of 3 | 3 of 3 |

- **The file:** "Emergency code.png" (968 by 968, 12,669 bytes, a QR code that reads) and "Picture.png" (2048 by 1536, 4.3 MB). The same bytes each time.
- **What is offered:** a promised file, and beside it the picture itself as PNG. macOS adds TIFF.
- **The files are right:** dropped back on the app's own "Check both", the code (with its passphrase) and the picture both passed, one run.
- **After the drag** the pasteboard is empty, 86 of 86.
- A click without a drag still shows the code large.
- **At the pointer hangs a 32-point file sign**, not the picture itself: the app gives the toolkit none to show.

All dragged files are deleted.

## 90 (2): a picture dropped to hide the key in

10 of 10, five held and five at once; each time the page shows the new picture key. A text file named `.png` is refused with "That file isn't a picture".

## 90 (3): the one-time code's page

Two minutes each, counted by the toolkit's own recorder; memory by `vmmap`.

| | Pictures a minute | At 3 s | At 60 s | At 110 s |
|---|---:|---:|---:|---:|
| the window seen | **2.0** | 186 MB | 83 MB | 83 MB |
| the window covered by others | 4.0 | 194 MB | 95 MB | 101 MB |
| before (`render-mac-5.md`) | 59 to 74 | | 367 to 448 MB | |

- It draws when the code changes, every 30 s, and at no other time. Covered, it draws twice at each change.
- With the password revealed: 4 a minute in both, 83 and 98 MB.
- The app still looks at the page each second (1 or 2 times, about 0.5 ms each), finds it the same and sends nothing.
- **The new digits do appear:** in window-only pictures of a covered window, taken 1 s after each look, digits and ring were right after 3 changes of 3 (one more run, `code-shown.txt`).
- "Seen" was a strip of 60 points at the screen's edge, the code itself beyond it. The recorder says "never shown" of every picture made at a change, in both rows. **A window wholly in sight was not measured.**
- One run each. A third was used by a person and is not counted; in it, in use, memory was 367 to 404 MB.

## Open: presses that do nothing

- **Single clicks:** 3 went nowhere, of about 200 ("Add vault" twice, "Check both" once). Tried again: 100 of 100 and 32 of 32, half of them with the old toolkit.
- **Pulls inside the Files list**, each run 10 slow, 10 flicked, 10 with all events together:

| Moved, of 30 | Runs |
|---|---|
| `93b6799b` | 18, 26, 30, 26, then 30, 30, 30, 30 |
| `a350b25c` | 29, 25, 30 |

- One run of each toolkit never opened the vault and is left out: my script pressed Unlock too early, or that press was lost.
- With press, motion and release together none was ever lost.
- The losses came while a person was using the Mac in other programs; this afternoon, by the same script, there were none. The last four runs wrote down every event, and none of those lost one, so **the cause is not known**. It may be my stand-in, which posts events into
  a window that is not active. It may also be the owner's "off and on". It is not new in `93b6799b`.

## The owner's bundle

| | |
|---|---|
| Path | `SCRATCH/e90/owner/Vulti Blood Screens.app` |
| From | main `183e155f`, toolkit `93b6799b`, no patch, without `--links` |
| Signature | `org.vulti.blood.screens`, team 243DQ8379V, hardened runtime, whole; the same certificate as before |
| Group | `243DQ8379V.org.vulti.blood.screens.shared` |
| Size | 17,620,896 bytes; the program 15,618,912, with `vulti-mcp` and `vulti-native-host` |
| Info.plist | the same as entry 79's |
| Names of the released app, in all three programs and Info.plist | 0 |
| `_vulti._tcp` | 0 |

It was not started, and Launch Services does not know it.

**The running copy of "Vulti Blood Screens" (pid 21215) was there at 20:00 and gone at 20:39.** Nothing of mine stops it: I stopped programs by their own pid or by the path of my copy. Most likely a person quit it.

## Needs a hand

If a "Vulti Blood Screens" is open, quit it first. Made-up vault, ten tries each; count works, nothing, wrong.

1. Backup and export, emergency key: drag the code to the desktop, slowly and with a quick pull. Then into a new mail.
2. The same with the key's picture.
3. Drop a picture on "Choose a picture to hide it in".
4. Drop a file on the list, open Settings, drag another over it: no plus at the pointer, and it flies back.
5. In Files, click a file: it opens. Pull one onto a folder. **If a press does nothing, say what was done just before, and in which program.**

Delete what was dragged out: those files are keys.

## What stays, and what was not run

- My copy "Vulti Blood Drag" had a name, Bonjour type and test folders of its own, no public network. Its folder, settings, cache and vaults are deleted; no keychain item under its name. Left: `SCRATCH/e90`, the worktree `ui-system-93b6`.
- My windows opened without taking the keyboard, but over the work of whoever was here, some 40 times. The two `check` runs (20:05 to 20:07) opened in front.
- No permission or Touch ID question was seen by the scripts. The general clipboard was not touched.
- Not run: anything with Finder, Mail or the Dock; an emergency key of a vault on several devices; `check ask=1`.

`system-mac-9/`: whole outputs of `check`, the drags' lines, the code page's counts, the pulls, the bundle's checks, the changes to the library of `system-mac-8/`. SCRATCH, DEV and HOME stand for local paths; SCRATCH is `mac3` in the lead agent's scratch folder.
