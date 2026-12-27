# The notes editor

For screens D (rows 107-110). In the toolkit on `vultisig/blood` `vulti/ui-secure`. Shown on Linux without a window; **not run on a Mac**, and no accessibility reviewer has seen it.
What it must match: `NoteEditor.swift` at 3f6bfc16.

`v.editor` could not be extended to this: it draws one text in one font, and the scene gives it no click, no key and no caret (`slab/field.blood`, `step.blood`: every `.MultiLine` field is left out).
So this is a view of its own, `v.rich_editor`.

## What D calls

`blood/ui_secure/notes_cost/real.blood` has all of this working with `app.note_text`: `looks`, `enter` and `back` there can be copied as they are.

```blood
struct Note { text: ui.RichText, .. }                      // a handle of 8 bytes: copy it, keep it when the view is gone. `ui.RichText.none()` where there is none

n.text = ui.RichText.new(opening, looks)                    // the caret goes to the end
v.scroll("in", ui.Box.fill()) { mut v =>                    // no padding here: it is the editor's, so that a click in the margin reaches the text
    v.rich_editor("text", tr("Text"), n.text, ui.RichSpec {
        width: page_w, min_h: page_h                        // it fills the page and grows with its text
        base: ui.RichBase { size: 14.0, ink: c.text }
        style: v.style(ui.Style { pad: ui.Insets.xy(33.0, 20.0) }), caret: .Some(c.primary), selection: .None
    }, |move x| Msg.Note { change: move x })
}

// in update
let did = n.text.apply_change(move change, looks, enter, back)
if did.tapped is .Some(t) { .. }                            // t.tag, t.at: the unit where the look begins that was clicked
if did.text { .. }                                          // changed: save in a second and a half

n.text.edit(move e, looks)                                  // the bar's buttons, a tick: one step of undo, with the selection it asks for
n.text.selection()                                          // (at, len), as the person has it now
n.text.with_units(|t: [u16]| ..)   n.text.with_text(|t: str| ..)   n.text.with_bytes(|b: [u8]| ..)      // lent: wiped behind you; do not use the same text inside
n.text.relook(.None, looks)                                 // dark or light: every line
n.text.relook(.Some(tag), looks)                            // a picture came: the lines with this tag
n.text.wipe()                                               // empty, the handle stays good. With c.forget_drawn()
n.text.close()                                              // frees it: once, when the note is left for good, or it stays in memory
```

The padding is 33 by 20, not 28: AppKit leaves 5 points more beside each line (`lineFragmentPadding`).

Places and lengths are UTF-16 units. **`looks` answers for one line**, without its line break, places from the line's beginning; it may capture:

```blood
looks: |line: [u16], mut carry: u32, mut out: Vec<ui.Look>|      // carry: what a line hands to the next, 0 for the first. D's `fence`
```

After a key the toolkit asks for the changed lines and goes on only while `carry` differs from what it was. The looks of a whole note of 100,000 bytes take 1.7 to 2.7 ms, those of a line 2 µs.
`enter` and `back` are `|t: [u16], at: u64| -> Option<ui.RichEdit>` over the whole text: `note_text.newline` and `backspace`. `.None` is the ordinary key. `RichEdit` is D's `Edit`.

Lines end as `getLineStart` has them: LF, CR, CR LF as one, U+0085, U+2028, U+2029. Chords the editor does not know (B, I, K, ', Shift with X, L, 7, 8) go to `v.key`.
It takes Cmd with A, C, X, V, Z and Shift-Z, the arrows, Home, End, Backspace and Delete.

### A look: `ui.Look { at, len, what }`

The later one wins where two say the same thing of a letter; different things add up (bold and struck and gold).

| Of a stretch | |
|---|---|
| `Size { pt }`, `Weight { face }` (`ui.FACE_REGULAR`, `_MEDIUM`, `_SEMIBOLD`, `_BOLD`), `Italic`, `Mono` | the font |
| `Ink { color }`, `Ground { color }`, `Under`, `Strike` | |
| `Hidden` | laid out as nothing |
| `Clear` | has its place, is not drawn: an empty item's mark |
| `Tap { tag }` | a single click goes to the app as `did.tapped`; the caret stays. Tags are the app's, not 0 |

| Of the whole line | |
|---|---|
| `Indent { first, rest }`, `Space { above, below }`, `Leading { pt }` | points |
| `HangBehind` | the following rows begin where this stretch ends: a number's line |
| `EndAtIndent` | this stretch ends at the indent: an empty item's mark (Swift 205-209) |
| `Lead { lead: ui.Lead { shape, x, size, ink, tag } }` | this stretch is the line's own mark: the caret goes behind it, and back over it to the line above. `shape`: `Nothing` (a heading), `Dot`, `Box { on }`, `Bar`, `Rule`. `x` is the left edge from the text's. With a tag it takes clicks over the whole margin of the first row. A number's line has no `Lead` |
| `Room { room: ui.LineRoom { image, w, h, most_w, most_h, less, radius, above, below, tag } }` | a picture under the line: its own size, fitted at each resize. The Swift's: `most_w: 640, most_h: 420, radius: 10, above: 6, below: 4` (its "less 10" is in the padding of 33). Without an image it takes no room and its `tag` finds the line again |

### The caret

The toolkit's own rule, from `Hidden`, `Clear` and `Lead`, for a bare caret and not for a selection; off while an input method composes. Held against `note_text.caret` over 4,000 notes from
`note_check.py`, from every place to every place within 8 units: 1,761,723 answers, none differs (`linux.sh notes`).

Undo and redo are the editor's. Typing in one go is one step; a click, an arrow, Return, a deletion, a paste or an app's edit begins a new one. The selection comes back with the text.
Up to 1,000 steps or 1 MiB. `edit` takes the selection from the text, where the toolkit keeps it as the caret moves: no message is needed first.

## How it works

- **A table of lines** (bytes, units, height, carry), and for each its looks; for those seen, also where each letter stands. A key replaces the text and one line's entries.
- **Measured by the host, one call a font stretch**, with the shaper that draws, so kerning is right inside a stretch. Rows are cut by the toolkit: at blanks, after a hyphen, and between
  characters that are written without blanks. Another width sets the lines in view again.
- **Only the rows in view** become text runs, just before the frame is shown: scrolling does not call `draw`. Lines nobody has seen count with a guessed height and are measured in later
  frames, 6,000 bytes a frame; what is in view stays where it is. The scroll bar's thumb may move a little meanwhile.
- **Fonts:** six new slots, `ui.FACE_ITALIC` to `FACE_MONO_BOLD_ITALIC`, the system's own faces: SF by its italic trait, SF Mono in bold; Fontconfig; DirectWrite. On Linux each is a file
  of its own (`linux.sh words`). The Mac's and Windows' are written and not run.
- **Input methods** see up to 4,096 bytes around the caret. What is composed stands in its line, underlined.
- **Secrecy:** the text, its undo, what is lent and what a change carries lie in blocks that are wiped. The frame has the rows in view only, and `c.forget_drawn()` wipes them. A search of the
  process's memory after typing, pasting, composing, copying, cutting, undo, `wipe` and one frame finds nothing (`secret_residue_tests`). Copying is an ordinary copy, as in the Swift; the system has
  that one. Single letters on their way in from the keyboard are not wiped one by one. The Swift wipes none of this.

## Measured

Linux, no window, release: `linux.sh notes`, `cost`. No font is measured by a host here, so the shaper's time is missing; nor is what a screen reader is told in these numbers; it is in the suite's. µs; two runs.

| A key and its frame, in a note of | 400 bytes | 3,400 | 100,000 |
|---|---|---|---|
| a letter | 25-32 | 45-55 | 75-91 |
| Backspace (asks `note_text.backspace`) | 36-44 | 61-77 | 266-345 |
| Return in a list, and undo | 31-38 | 53-67 | 219-262 |
| Left, Down | 10-13 | 31-44 | 42-59 |
| the longest single one of all these | 98 | 146 | 587 |
| *`secret_editor`, a letter* | *31-33* | *52-58* | *523-613* |

| Once | |
|---|---|
| opening 100,000 bytes: `RichText.new`, with the looks of every line | 4,100-5,100 |
| its first frame; the longest of the 60 after it | 652-716; 363-446 |
| ``` typed above 100,000 bytes, so that everything becomes code | 600-1,090 |
| a letter in **one line** of 2,000 / 10,000 / 100,000 bytes | 137-261 / 509-922 / 5,300-7,700 |

Under 1 ms a key, then, but for one line of over some 10,000 bytes, and opening a note of 100,000 bytes takes one frame longer. The suite holds a key, its frame and the message for a screen reader at 100,000 bytes under 1 ms, in its slower build.
On the Mac, against the Swift page with the same notes: in a run through the queue, once D's page has it.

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

## VoiceOver

It hears the Markdown marks, as in the Swift, whose view keeps every character and changes attributes only (`NoteEditor.swift:83`, set at line 1079): decided 2026-12-27.

- The editor is a text area (`AXTextArea`) with the note as its value, its length, selection, the line of the caret, the line for a place, the range of a line, the text of a range, the frame of
  a range, the character at a point, and the range in view. Offered by this editor alone; a secure field answers none of them.
- **Lines are the rows where they are in view**, and whole lines elsewhere. A range out of view answers with the editor's own frame.
- The host has a copy of the text (`pkg/ui/ui_text_area.h`). It is sent the piece that changed, the selection and the rows in view, and is told all of it again when it says that a piece does not fit.
  **It has one only while the editor's node is in the tree** (`window/areas.blood`): the tree goes first, then the texts. Under a sheet, or closed, the editor has no copy there, and it gets
  the whole text with the frame that brings it back. `forget_drawn` takes every copy, whatever covers the editor.
  It is overwritten when the editor goes, when it needs a larger block, and when the window closes. **The strings that AppKit asks for are its own to free**; they are made so that their bytes are
  overwritten with the last reference.
- Checked on Linux: the area in C against a slow reading of the same questions over 3,000 edits (once with address and undefined-behaviour checks), the toolkit's messages through it (in the suite), and
  `a11y_mac.m` itself over the stand-in for AppKit (`linux.sh ax`, 33 checks).
- The first version (5ae75d24) kept a note in the host after Lock when it had changed under a sheet, and read as empty after a sheet; a11y found both (`a11y-text-area.md`). `rich_a11y_tests.blood` runs
  the toolkit's own code for it with a host as strict as the Mac's, and `secret_residue_tests.blood` searches the memory after Lock, with that host. 
- **Every block at the moment it is freed** (`linux.sh freed`): a shim in the place of `free` looks for the tests' word, before anything can use the block again. Letters typed, composed, pasted, cut and
  undone in a note inside a part of a page: 0 blocks. It names the function where one is found; 9 broken copies out of 9 were noticed, each at its function. Not watched there: the host's own way in
  (`field_ime_text`, the clipboard's text), whose wiping was checked by reading.
- Setting the caret and the selection from a screen reader is a11y's (3ca0629f, `a11y-text-area.md`). On Linux and Windows the editor is a field with a name and no text.

## Not as in the Swift, or not known

- Space above a heading on the first line: here it is there; whether TextKit leaves it out at the top is to be looked at on the Mac.
- With several letters typed within one frame, Up and Down go by the line's old rows until the frame is drawn.
