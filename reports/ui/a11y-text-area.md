# The notes editor for a screen reader: a check

2026-12-27. First at toolkit 5ae75d24, again at e63e3896 (secure's mend). Read and run on Linux only; no Mac, no VoiceOver.

## Now

- **Both faults below are mended** (`window/areas.blood`). Its tests in `rich_a11y_tests.blood` cover both cases against the code itself, so my own probe is gone.
- **A third fault, found while testing that: a note's text was freed without being overwritten.** `RichText.new` made a copy of the whole text and gave it
  back with the words in it; each typed or pasted change was copied once more on its way to its field. So after Lock a copy of every opened
  note could still be in freed memory. The memory test missed it because such blocks are mostly used again at once. Mended in 823e0d8e, with tests.
- **A reader can move the caret** (3ca06291): in a note and in plain fields, by `setAccessibilitySelectedTextRange:`. Secret, disabled and read-only fields refuse,
  and so does a field while something is composed in it. The answer changes with the next frame, not at once.
- `setAccessibilityValue:`, `setAccessibilitySelectedText:` and `setAccessibilityVisibleCharacterRange:` are no longer offered: nothing came of them.

**Still open, by reading only, for the secure topic:**
- an editor inside a `View.scope` gets one more copy of the change (`clone_field_request`), which is not overwritten;
- the text of an `Input.Commit` or `Input.Preedit` itself is freed as it is.

**For a person with VoiceOver:** does its cursor take the insertion point along in a note, and does Voice Control select a word?

---

What follows is the first check, at 5ae75d24.

## Faults to mend first

**1. After a sheet closes, the note reads as empty.** A sheet's backdrop takes the editor out of the tree, and the host then drops its text. When the
editor is back, `flush_areas` finds the same message as last time and sends nothing. Closing the note and opening it again does the same. The next
edit or scroll mends it: the piece is refused, and the frame after that sends the whole text.

**2. The note's text can stay in the host after the editor is gone.** The host drops a text only when its node leaves the tree. If the editor first
appears under a sheet, or the note changes under one, the text is sent for a node that is not in the tree. Nothing removes it until the window closes,
and `forget_drawn` does not reach it either. So the app can lock with the whole note still in memory.

In the second case the host also takes a piece at place 0 for the whole text: a reader would then hear only the new letters.

**The test** (17e061e0, since removed): the scene, the tree and the editor are the toolkit's; `flush_areas` is copied word for word, because
the real one calls the C host. Both of its tests fail at 5ae75d24.

**Proposed mend:**
- Send the tree before the texts, and a text only for a node that is in the tree.
- When a node leaves the tree: `told = false`, and overwrite and empty `area_msg`.
- In `a11y_mac.m`: refuse a text whose node is not there, and refuse a piece when there is no text yet, at place 0 as well. Drop the text of every
  removed id, not only of known fields.
- Let `UI_SYS_FORGET_TEXTS` drop the texts as well. The window then has to send them whole again.

## What holds

| Asked | Found |
|---|---|
| no `super` for the old action methods | none; the new code calls no `super` at all |
| a secret field gives no value, length, selection, range or line | holds, also when a text is sent for its node by mistake: `area` answers for the plain text role only. Such a text would still be kept until the node goes |
| other fields | do not offer the questions about lines and ranges |
| broken messages | refused whole, nothing changed |
| long notes | each question walks the text from its start; nothing to mend at 100,000 bytes |

## Moving the caret from VoiceOver

**Needed for parity: yes.** `NSTextView` lets a reader set the selection. VoiceOver can keep the insertion point with its own cursor, and Voice Control selects and
corrects words that way. Without it, arrow keys and Shift still move the caret and are read out, so a note can be used, only less well. Our plain
one-line fields have the same gap, so the mend should serve both. Not needed to try the editor out; needed before we call it equal to the Swift app.

**How much:** some 100 lines, half of them tests. Most of the way exists: `EV_SELECT` carries a start and an end to `Input.SelectText`, and
`RichBook.byte_of` turns a place into a byte. New are:
- the setter in `a11y_mac.m`, for the plain role only, never for a secret or a disabled field;
- a way for the range to reach the inbox, since an action carries one number;
- a mark that the places count in the whole text: today they count in the part that the input method was told.

It touches the event path, so the coordinator should know first.

**To measure on the Mac:** whether `AXUIElementIsAttributeSettable` says yes for `AXSelectedTextRange` on our fields today. `NSAccessibilityElement` may answer
yes and then do nothing. If so, the setter should be refused until it works.

**Also less than `NSTextView`:** no fonts or styles in the attributed text, so a reader cannot say "bold" or "heading"; and links and check boxes in a note are not
elements of their own. I have not looked at what the Swift editor tells there.
