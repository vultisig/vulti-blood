# What a screen reader meets while something moves (`vulti/ui-motion`)

## Second look, at c7b92f6f (2026-12-27): good to merge

All five faults below are mended; render took the patch and the 9 tests (`pkg/ui/a11y_motion_tests.blood`), and all 9 pass. For 3 and 4 `commit` now works out beside each row where it ends, and the tree is made from that.

**Looked at in a way of my own:** `mac/ui-probes/a11y/motion/run.sh <toolkit>`, `a11y_rest_tests.blood`. After each change the whole tree of its **first** frame (names, order, boxes to a tenth of a point) is compared with one made anew when all is at rest, and nothing may be told
in between. 21 changes, some cut short after 4 or 5 frames: pages, a sheet, lock, reveal, rows that turn, go and come, a scrolled list, a box shown at 0.8; at travel 0.25 and 1.0, left to right and right to left, full and less motion; and a page taken by two fingers, kept and let go. **0 differences.**
Six wrong copies of `push_rest`, all noticed. The first form of the test missed two of them, as the tree is not made anew at rest when nothing calls for it; so an error there would **stay**, and this test is worth having beside the toolkit's.

**Both small things below are mended at d07d9792**, and the test is the toolkit's now (read, and six test files run: 98 of 98).

Two small things, neither in the way:
- **Text with a padding of its own in a box that grows** is told up to half a point off (default sheet, padding 10), and once more when all is at rest: `a11y_node_rect` takes the padding as it is shown now, not at rest.
- **A page held by two fingers** is told where the fingers have it, so what they push out of the window leaves the tree ("Far" at the right edge) and comes back. Better where it stands at rest until it is let go: then nothing is told while the fingers move. That the page beneath is not told is right.

For the screens: **with VoiceOver two fingers do something else**, so a page that is swiped back needs its Back button and Escape as well.

Not known: anything of it on a Mac.

# The first look, at 5bdff386

2026-12-27, by a11y, for render. Pages, sheets, rows, swaps and rolling digits, frame by frame at 60 Hz, from the tree that the toolkit gives the host. Tests on Linux; the Mac's side was **read, not run**.

**Verdict: what leaves is right everywhere; what comes has five faults.** Fault 1 is one for everybody: it loses the keyboard focus. Two are mended by `mac/ui-probes/a11y/motion/mend.patch` (two files, 12 lines),
one is a line of documentation in the same patch, and two are one change in `commit`, which is render's to shape.

9 tests, now the toolkit's: at 5bdff386 4 failed, with the patch 2 (faults 3 and 4). Tests and patch as they were: vulti-blood `f3e58c9c`.

## Faults

| | What | Seen | Mend |
|---|---|---|---|
| **1** | **A focus asked for with a page is lost** when the field starts outside its place: always at `travel: 1.0` (the iPhone's), and at 0.25 for a field in the last quarter of the width | after the page stands, nothing has the focus. `resolve_pending_focus` waits for a node that is see-through on its way in, but not for one that is still clipped away | in the patch, tested at 0, 0.25 and 1.0; a page taken back at once keeps no focus waiting |
| **2** | **The first thing in an open sheet is a button without a name, as large as the window**: the shade with `on_dismiss`. And the sheet is no dialog | `button`, then "New login" | in the patch: the shade is `decorative()`, as the one in `kit/dialog.blood` is, and the sheet says `describe_dialog()` |
| **3** | **For one frame there is no page at all**, at each change, also with less motion: the old one is out and the new one has alpha 0 | 12 nodes, then 5 (boxes only), then 32. A reader that asks in between finds an empty window | see below |
| **4** | **Until all is at rest, 0.6 to 0.7 s, the tree has things where they were in the second frame**: 96 points beside their place, 384 at `travel: 1.0`; two rows that change places have each other's place. The reader's frame and its answer to "what is under the pointer" are wrong for that long. **Going back, the list's rows have no name for 5 frames**, as their words are still clipped away | rows: "button", "button", "button" | see below |
| **5** | `View.rolling` says: give the parent the whole with `View.describe`. That adds a value to a box and leaves the seven letters to be read one by one; and a digit that rolls is missing for a frame | tree | the patch corrects the comment: a box of its own with `describe_combined()` and `describe_name(code)`. So read as one the whole time (test) |

**Faults 3 and 4, one change:** the tree should tell what a motion ends in, not where it is. Then a change of page is one update, complete, in its first frame, and nothing follows. I tried it as a second `commit`
without tracks for the tree alone: `commit` may not allocate, so that needs its own reserved rows, and a second `Shown` holds a second copy of what fades, which must be wiped. Better inside `commit`: beside `presented`,
`clip` and `alpha`, the same three without the tracks, only while something moves. The two tests that fail say what is wanted. **Not a reason to hold the merge**; 1 and 2 are.

## Right as it is

| Asked | Found (tests) |
|---|---|
| A page, a sheet, a row, a native view that leaves | out of the tree in the frame it goes. The native view's box is told `leaving` for as long as it fades |
| Focus in what leaves | gone in that frame, and the reader is told |
| Locking, full, less and no motion | nothing of the open window in the first locked frame |
| Behind a sheet | out of reach in its first frame, and back in the frame it closes |
| Less motion | everything in its place from the second frame; fault 3 stays |
| A page asked back on its way out | whole in its first frame, with the names |
| The Mac's box of a leaving view (read) | no clicks, no keys, `isAccessibilityHidden`; the page's element that led to it is gone |

## For the screens

- **Escape:** `v.sheet` has none of its own; `kit.dialog` has. The body needs `v.on_key(.Escape, ..)`.
- **After a sheet closes, the field or button that the keyboard was on before it has the focus again** (on `vulti/ui-a11y` since a280c9a6, not yet in `ui-all`). Three exceptions, where nothing has it: a page that was replaced meanwhile; a password field that had the focus when the sheet went, unless what is below is a password field too; and an app that took the focus away itself. Tab then goes to the first control and Shift+Tab to the last, and the Mac is told that the focus is on the window's view. Where VoiceOver's cursor lands then has to be heard on a Mac.
- **Nothing is announced when a page changes.** The Mac is told that the layout changed, and the focus if one was asked for. A page without a field asks for none: whether VoiceOver then begins at the new page's
  top is a question for the 20 minutes with VoiceOver.

## Not known here

On a Mac: that VoiceOver passes over a box with `isAccessibilityHidden` while it fades, also when it stood in it; and that the system's caret (`UiCaretBox`, beside the page's view) is not met as an element of its own.
