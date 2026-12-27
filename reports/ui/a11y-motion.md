# What a screen reader meets while something moves (`vulti/ui-motion` 5bdff386)

2026-12-27, by a11y, for render. Pages, sheets, rows, swaps and rolling digits, frame by frame at 60 Hz, from the tree that the toolkit gives the host. Tests on Linux; the Mac's side was **read, not run**.

**Verdict: what leaves is right everywhere; what comes has five faults.** Fault 1 is one for everybody: it loses the keyboard focus. Two are mended by `mac/ui-probes/a11y/motion/mend.patch` (two files, 12 lines),
one is a line of documentation in the same patch, and two are one change in `commit`, which is render's to shape.

`mac/ui-probes/a11y/motion/run.sh <toolkit> [mend]`: 9 tests. As it is 4 fail, with the patch 2 (faults 3 and 4).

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
- **After a sheet closes nothing has the focus**, as before. The app asks for it with the message that closes.
- **Nothing is announced when a page changes.** The Mac is told that the layout changed, and the focus if one was asked for. A page without a field asks for none: whether VoiceOver then begins at the new page's
  top is a question for the 20 minutes with VoiceOver.

## Not known here

On a Mac: that VoiceOver passes over a box with `isAccessibilityHidden` while it fades, also when it stood in it; and that the system's caret (`UiCaretBox`, beside the page's view) is not met as an element of its own.
