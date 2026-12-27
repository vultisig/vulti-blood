# Drag and drop: what there is, what was wrong, who joins what

2026-12-27, for the owner's "I noticed drag and drop didn't work (off and on)". Found by reading and by tests on Linux. **No Mac has run the mends**; the steps to try are in `reports/handoff/mac/ui/system.md`, step 5,
points 2 and 3, and entry 77 of the queue for the app.

## Why it could work off and on

| | What went wrong | When | Whose | Now |
|---|---|---|---|---|
| 1 | **A drag inside the list dropped nothing.** The app says what it carries only after the pointer has moved. If the motion and the release came to the app together, the release was over before it had said so | a quick pull; any pull while the app is busy (a sync, a save, a large list) | toolkit | **mended**: the release waits one turn. Tested, with the old way failing |
| 2 | **A drag out of the window did not begin.** It must be begun with the mouse event that caused it. We asked AppKit for its latest event, and that is often the shell's own wake-up | by chance, more often while something moves on screen | toolkit | **mended**: the press and its motions are kept |
| 3 | **A drop flew back.** Whether a view takes the files is known one turn after they come over the window; until then the answer was no, and AppKit asks for the last time as the button is let go | files thrown at the window, let go within a frame or two | toolkit | **mended**: until Blood has answered it is a yes |
| 4 | **A layer over the page may have kept drops from it.** A sheet, a banner or anything else drawn as an overlay is a view of its own on the Mac, and it took no drags. Whether AppKit looks past it I do not know | while such a layer is there | toolkit | **mended either way**: it hands drags on. The probe asks AppKit which it was |
| 5 | **The wrong file could be moved.** Rows of the Files list are named by their place, so a list that changes under a held row gives the pointer another file | a sync or a save during the drag | app (B) | mended by B, lands in its next turn |
| 6 | A picture dropped where one is chosen to hide the key in becomes a file to keep | always there | app (A) | in `system-drag-out.patch` |
| 7 | **A click on a file in the Files list opens nothing.** The toolkit sends no click for what can be dragged, and a file's row can be. A screen reader's press and Return still open it, so no test saw it | always, with the mouse | app (B) | shown by a test; `system-row-click.patch` |

**From the Mac's run of `a350b25c`** (`reports/handoff/mac/ui/system-mac-8.md`): 1 to 3 are mended there, 4 was none. Mend 3 brought **a new fault: files let go over an open sheet were taken and lost.** Two causes, both mended in
`b7667209`, not yet run on a Mac: the "no" was not sent again after an earlier drop; and until Blood has answered it was a yes everywhere. Now it is a no where a sheet lies under the pointer. A view that takes files *inside* a sheet gets a
file that is let go at once only from the second moment on, before that it flies back; the app has none.

**From the Mac's run of `93b6799b`** (`system-mac-9.md`): pulls and a few clicks lost while a person used another program, on the old toolkit too. **The likely cause, not shown on a Mac:** the window loses the keys just after the press, and
Blood gave the press up at that. Read from the counts: with press, motion and release in one turn none was ever lost; a pull of 0.12 s was lost as often as one of 0.55 s, so it is something the press itself sets off; and with the program
in front nothing was lost. On Linux the same order of events loses the pull in the old way, by a test. Since `e7ba34a6` the Mac host says whether a button is still held, and the press goes on, as in AppKit. It is given up when its release was missed:
a sheet came over the window, or the pointer moves with no button down. To tell for sure: count `windowDidResignKey:` between press and release in the scripted pulls, old and new.

Not a fault, but it can look like one: a **login** is not dragged, only files and notes (as in the Swift); while a **sheet** is open the page behind takes nothing (as in the Swift); the **Dock icon** takes files only in a
bundle built with document types (`mac/ui-shell/bundle.sh` leaves them out of a build that is only tried); only **files** are taken, not a picture dragged out of a web page (as in the Swift's window).

## What there is

| | Toolkit | App | Rows |
|---|---|---|---|
| Files onto the window | `sh.accept_files()`, `.FilesOver`, `.FilesLeave`, `.FilesDropped` | the list, the locked home | 40, 104 |
| An image onto Scan, Choose image, Check key | the same | there | 17, 133 |
| Files onto the Dock icon, Open With | `SystemEvent.OpenFile` | there | 104 |
| A file onto a folder, inside the list | `sh.carry(..)`, `.ItemOver`, `.ItemDropped` | there | 114 |
| Files from the Finder onto a folder's row | the same as onto the window | they go to the open folder, as in the Swift: decided so | 104 |
| **The key's picture or code out** | `sh.drag_picture(..)`: one file with its name and ending, or the bytes to a program that takes pictures; wiped after | **missing** | 127: `system-drag-out.patch`, for A |
| A picture that is no file, in | `sh.accept_pictures()` | not used | - |

## Not done

- A long list does not scroll by itself when something is held at its edge.
- What is dragged out cannot be dropped back into the same window: it is refused.

## The two patches, for the app's owners

Both apply to main at `5dd41b53` with `git apply`, alone or together, and compile on the toolkit the app is pinned to (`4b4cde86`) as well as on `a350b25c`. **The drag itself needs `a350b25c`**: on the old one it begins only
now and then (fault 2). Tests: 4 new and 1 new, all pass; the app's fast tests on both patches, before main moved on: 489 of 489. 10 broken copies, all caught. The slow tests and a Mac: not run.

**`system-drag-out.patch`** (A; `key_pictures.blood`, `sharing.blood` are C's). `screens/key_drag.blood` is new.
- The code and the picture can be pulled out of their pages: `Emergency code.png`, `Picture.png`, or `Picture.jpeg` for one that another device made (`.jpg` only when it is saved, as in the Swift, where macOS adds the ending to what is dragged).
- The file is made on a job's thread when the button goes down, so a page nobody drags from has no copy more. It is overwritten when the drag is over, when it is let go, when the page closes, when a sheet comes over it, and at Lock.
- A click still shows it large; a pull that comes back to where it began does not.
- At the pointer is macOS's sign for a picture, not the key itself at 120 points as in the Swift: a small copy would stay in memory that AppKit does not overwrite. **A row for `visual-differences.md`, if it is to stay so.**
- A picture dropped on the page that asks for one is taken for the key, not kept as a file.
- A test that a page with a sheet over it takes no drop, beside the sheet or on it.

**`system-row-click.patch`** (B). A release that was no pull opens the file.

## The click, in the toolkit (`v.on_pull`)

Every control with `v.on_drag` loses its click, on purpose, and upstream tests it: a slider's press has set its value already, and its click is a step up. Sent for every one, each press on a slider would also
step it (a broken copy shows that). So `on_drag` stays as it is, and a control that is **clicked and can also be pulled away** has its own call from `c08e2f06`: `v.on_pull`, right after the button.

- Until the pointer is more than 4 pt from its press, the app hears nothing. Let go before that, on the control, its own click is sent.
- After that the app hears `Move`, `End` and `Cancel`, never `Start`, and no click follows, not even when the pointer comes back.
- 2 tests; the whole `pkg/ui` suite: 2,247 of 2,248, the one being the known `#embed` one. 8 broken copies, all caught. No Mac has run it. Upstream draft: `system-7-pull.md`.

Both patches above are right on the old toolkit and on this one, unchanged: nothing is sent twice. Once the app is pinned to `c08e2f06` or later, a file's row can say it shorter: `v.on_pull` with `.Move => Carry`, `_ => End`, and no
`pulled` or `msg.clone()` of its own. The key's pages stay with `on_drag`: they make the file ready at the press.

**What can be dragged in the app today** (main at `de4850ce`): the rows of files and notes in the Files list, and nothing else. A folder's row takes drops, but is not dragged, and its click works. The rows of
logins, of Settings and of every other list are plain buttons. With the patch for 127 also the key's code and picture.
