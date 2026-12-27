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
| 5 | **The wrong file could be moved.** Rows of the Files list are named by their place, so a list that changes under a held row gives the pointer another file | a sync or a save during the drag | app (B, D) | told to B |
| 6 | A picture dropped where one is chosen to hide the key in becomes a file to keep | always there | app (A) | told to A |

Not a fault, but it can look like one: a **login** is not dragged, only files and notes (as in the Swift); while a **sheet** is open the page behind takes nothing (as in the Swift); the **Dock icon** takes files only in a
bundle built with document types (`mac/ui-shell/bundle.sh` leaves them out of a build that is only tried); only **files** are taken, not a picture dragged out of a web page (as in the Swift's window).

## What there is

| | Toolkit | App | Rows |
|---|---|---|---|
| Files onto the window | `sh.accept_files()`, `.FilesOver`, `.FilesLeave`, `.FilesDropped` | the list, the locked home | 40, 104 |
| An image onto Scan, Choose image, Check key | the same | there | 17, 133 |
| Files onto the Dock icon, Open With | `SystemEvent.OpenFile` | there | 104 |
| A file onto a folder, inside the list | `sh.carry(..)`, `.ItemOver`, `.ItemDropped` | there | 114 |
| Files from the Finder onto a folder's row | the same as onto the window | they go to the open folder, as in the Swift | 104; B may do better |
| **The key's picture or code out** | `sh.drag_picture(..)`: one file with its name and ending, or the bytes to a program that takes pictures; wiped after | **missing** | 127: offered to A as a patch |
| A picture that is no file, in | `sh.accept_pictures()` | not used | - |

## Not done

- A long list does not scroll by itself when something is held at its edge.
- What is dragged out cannot be dropped back into the same window: it is refused.
