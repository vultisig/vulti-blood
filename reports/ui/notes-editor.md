# The notes editor: a design, nothing built yet

For screens D (rows 107-110) and the coordinator. Toolkit: `vultisig/blood`, from `vulti/ui-all` d494b014. What it must match: `NoteEditor.swift` at 3f6bfc16.
Four questions are at the end; the first three change the API.

## Where we start

`v.editor` cannot be extended to this. It draws one text in one font, and the scene gives it no click, no key and no caret (`slab/field.blood:251` leaves out every `.MultiLine`
field; the same for keys, `step.blood:4016`). The editor whose speed was meant is `v.secret_editor`: one monospaced font, no copy, no undo, no input method.
So this is a new view, `v.rich_editor`. It takes its handling of keys, drags and scrolling to the caret from `secret_editor`.

## What D calls

Names may still change; the shape is what I ask about. Places and lengths are UTF-16 units, as `app.note_text` has them, so D's rules and `note_check.py` stay as they are.
The toolkit keeps UTF-8 and translates.

```blood
struct Note { text: ui.RichText, .. }                       // in the app's state: text, selection, undo, layout

n.text = ui.RichText.new(opening, looks)                    // the caret goes to the end
v.scroll("in", ..) { mut v => v.rich_editor("text", tr("Text"), n.text, spec, |move c| Msg.Note { change: move c }) }

// in update
let did = n.text.apply_change(change, ui.RichRules { looks, enter, back })
if did.tapped is .Some(t) { .. }                            // t.tag, t.at: tick the box, open the link
if did.text { .. }                                          // changed: save in a second and a half

n.text.edit(e, looks)                                       // the bar's buttons, a tick: one step of undo, with the selection it asks for
n.text.with_units(|t: [u16]| ..)   n.text.selection()   n.text.wipe()
n.text.relook(tag, looks)                                   // a picture came: only the lines with this tag
```

**`looks` answers for one line, not for the note:**

```blood
looks: |line: [u16], mut carry: u32, mut out: Vec<ui.Look>|      // places from the line's beginning
```

`carry` is what a line hands to the next: D's `fence`. After a key the toolkit asks for the changed lines, and goes on only while `carry` differs from what it was. This is D's `line_look`
almost to the letter. It has to be so: the looks of a whole note of 100,000 bytes take 1.7 to 2.7 ms, those of a line 2 µs.

### A look: `(at, len, what)`

The later one wins where two say the same thing of a letter; different things add up (bold and struck and gold).

| Of a stretch | |
|---|---|
| `Size { pt }`, `Weight { w }`, `Italic`, `Mono` | the font |
| `Ink { color }`, `Ground { color }`, `Under`, `Strike` | |
| `Hidden` | laid out as nothing; the caret does not stand in it |
| `Clear` | has its place, is not drawn; the caret does not stand in it (an empty item's mark) |
| `Tap { tag }` | a single click does not move the caret but comes to the app as `did.tapped` (a link's words) |

| Of the whole line | |
|---|---|
| `Indent { first, rest }` | points |
| `HangBehind` | the following rows begin where this stretch ends: a number's line. Only the toolkit knows the width |
| `EndAtIndent` | this stretch ends at the indent: an empty item's mark (Swift lines 205-209) |
| `Space { above, below }`, `Leading { pt }` | |
| `Lead { what, tag }` | drawn before the first row, on the middle of its capitals: `Dot`, `Box { on }`, `Bar` (as high as the item), `Rule` (across the page), with size, place and colour. With a `tag` it takes clicks, over the whole margin of the first row as in the Swift. Its stretch is the line's own mark: the caret goes behind it, and back over it to the line above |
| `Room { image, w, h, radius }` | under the line, with the picture in it |

### The four hooks

1. **Click:** `Tap` and `Lead` with a tag; `did.tapped`.
2. **Caret:** built in, from `Hidden`, `Clear` and `Lead` (question 1). Off while an input method composes, as in the Swift.
3. **Return and Backspace:** `enter: |t: [u16], at| -> Option<ui.RichEdit>` and `back`, the same. They are `note_text.newline` and `backspace`; `.None` is the ordinary key. The edit takes the place of
   the key within the same turn (the Swift does it a turn later).
4. **An edit of the app's:** `edit`. `RichEdit` is D's `Edit`: `at, len, with, sel, sel_len`.

Undo and redo belong to the editor: Cmd-Z, Cmd-Shift-Z and the Edit menu. Typing in one go is one step; a click, an arrow, Return, a paste or an app's edit begins a new one. The selection comes back with
the text. `ui.doc`, which `v.editor` uses, is not used: it keeps 64 steps, one a letter, in strings that nothing wipes. Here: up to 1 MiB of changes, in blocks that are wiped.

## How it works

- **A table of lines** (bytes, units, rows, height, carry) and, for lines seen, their looks and where each letter stands. A key replaces the text, one line's entries, and nothing else.
- **Measured by the host, one call a font stretch** (`field_offsets`, the shaper that draws), so kerning is right inside a stretch. Rows are cut by the toolkit at blanks. The place of a letter
  does not depend on the width of the window: a resize cuts rows again and measures nothing.
- **Only the rows in view** become text runs. Lines not measured yet count with an estimated height; they are measured in later frames, at most 1 ms a frame, and what is in view stays where it is.
  So opening a long note does not wait for all of it. The scroll bar's thumb may move a little meanwhile.
- **Fonts:** the toolkit has no italic and one weight of the monospaced face. New: italic of regular, semibold and bold; monospaced bold, italic and both. Mac: the system fonts by their traits, as
  `NoteFont.with(bold:italic:)` does. Linux and Windows: the same slots through Fontconfig and DirectWrite.
- **Input methods** see the text around the caret: today's 4,096 bytes, but around the caret instead of nothing at all for a longer text. What is composed is drawn in its line with its font, underlined.
- **Accessibility:** a text area whose value is the note as plain text (question 2). The toolkit hands the host the changed piece, not the note: today a field's whole value is hashed each frame
  (0.12 to 0.14 ms at 100,000 bytes) and sent again at each key. New in `a11y_mac.m`, for VoiceOver to read by line and to point at a letter: line for a place, range of a line,
  text and frame of a range. **That file is the a11y session's; I would write it and they would check it, if you agree.**
- **Secrecy:** the text, its undo and the units lent to the hooks lie in blocks that are wiped when they move and at `wipe()`. The frame has the rows in view only; `Cmds.forget_drawn()` wipes them,
  and now also the host's copy for accessibility. Copying is an ordinary copy, as in the Swift. The Swift wipes none of this.

## Measured

On this Linux machine, no window, release build: `BLOOD_SRC=<clone> sh blood/ui_secure/linux.sh notes` and `cost`. Not on a Mac.

| µs, for a note of | 400 bytes | 3,400 | 100,000 |
|---|---|---|---|
| `secret_editor` today, key and frame | 31-33 | 52-58 | 523-613 |
| `v.editor` today, an edit and its frame | 6-9 | 27-34 | 659-909 |
| `app.note_text.looks`, whole note | 6-12 | 59-91 | 1,688-2,653 |
| `app.note_text.looks`, one line | 2 | 2 | 2 |
| UTF-8 to units and back, whole note | 0 | 0 | 12-33 |
| `note_text.caret` at the note's end | 2-5 | 5-7 | 160-208 |
| `note_text.backspace` at the note's end | 3-5 | 5-7 | 108-157 |
| **stand-in for this design:** key | 2-3 | 2-3 | 3-4 |
| **stand-in for this design:** its frame | 11-13 | 32-51 | 32-43 |

The stand-in replaces the text, asks D's rules for the line, cuts its rows and draws a window of 460 by 500. It leaves out: the host's measuring of the line, input methods, accessibility, undo, caret.

**What I promise to show:** a key and its frame in a 100,000-byte note under 1 ms with everything in, on this machine; aim 0.2 ms. On the Mac, against the Swift page with the same notes, in a run through the queue.
The Swift restyles the whole note at every key; how long that takes is not known until then.

Where it does not hold:
- Typing or removing ``` near the top changes the look of all lines below. Those down to the end of the view are done at once, the rest in later frames.
- One line of 100,000 bytes without a break costs what a whole note costs. I will measure it and say from which length a key is over 1 ms.

## Lost against NSTextView

From memory of AppKit, not tried. The Swift turns smart quotes and dashes off itself.

| | |
|---|---|
| Red marks under misspelt words, the menu with corrections | lost; possible later through `NSSpellChecker` |
| The Services menu; Look Up (three-finger tap, Ctrl-Cmd-D) | lost; possible later, both small: the host has the text and the rectangles |
| The right-click menu (Cut, Copy, Paste, Speech, Writing Tools) | lost; the app can show a menu of its own with the first three |
| Dragging selected text out, in or about | lost |
| Text replacements and inline predictions of the system | lost |
| A line that mixes right-to-left and left-to-right **with several looks** | each stretch is right, their order is not. Lines of one look are right |
| Copying with fonts, for a rich-text program | plain Markdown only |
| Kept: input methods, dead keys, the accent menu, dictation, the character panel, the Edit menu, Emacs keys (without Ctrl-T, Ctrl-Y), words and paragraphs by double and triple click | the first five go through `NSTextInputClient`, which the shell has; to be tried on the Mac |

## Built in this order

1. Lines, looks, layout and drawing, with the fonts; then clicks, caret, selection, scrolling.
2. Edits, hooks, undo, clipboard. **From here D can put it in place of the stand-in.**
3. Input methods and accessibility; wiping.
4. Speed, wrong copies that the tests must notice, a page for D, the run for the Mac.

Tests hold the editor against plain slow versions of itself: after each of some thousand made-up edits the table, looks and rows must equal those made afresh; undo to the beginning must give the first text.
D's 4,000 made-up notes serve for the caret.

## Questions

1. **D: may the caret rule be the toolkit's?** It would do what `note_text.caret` does, held against it over the 4,000 notes, and save its 0.16 to 0.21 ms at each arrow. I suggest yes; else a third function in `RichRules`.
2. **Coordinator, a11y: does VoiceOver hear the marks?** The Swift's value is the Markdown, so it says "- [x] milk" and `**`. I suggest the same: it also tells that a box is ticked, and places need no translation.
   Leaving hidden marks out reads better but would need words for each `Lead`, and be a difference from the Swift.
3. **D: is a line at a time enough for `looks`?** The one thing I know of that reaches over lines is the code block.
4. **Coordinator: which of the lost ones are wanted?** I suggest none before step 4, then Look Up and Services, then spelling.
