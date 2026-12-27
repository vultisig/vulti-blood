# Accessibility again, input methods, the notes editor (queue entries 41, 44, 45)

2026-12-27, 08:53 to 08:58 +04, the Mac session. Apple M5 Max, macOS 26.6, Xcode 27.2. Toolkit: vultisig/blood `vulti/ui-all` at `5ae75d24`, not
changed. vulti-blood main at `728d9799`, not mended. Blood: upstream v0.0.23 for `run.sh`, the fork's 0.0.23 for the notes editor, with a `std` store
made from the toolkit in scratch. Nobody at the keyboard, no permission question seen, no setting changed, VoiceOver off.

## Outcome

- **41: `run.sh` twice: 24 `yes`, 0 `NO` both times.** The two `NO` of `a11y-mac.md` are gone. `mac_smoke_tests`: 7 of 9 as written, 9 of 9 with one
  import added to its test program (`system-mac-4.md`).
- **44, the question: no.** `AXUIElementIsAttributeSettable` says no for `AXSelectedTextRange` on Name, Password and the note.
- **45: nothing was typed.** No Japanese, Korean or Chinese input source is switched on on this Mac, and the script stops there by itself.
- **44, the notes editor: 5 PASS, "all passed".** In the picture one thing is not as `secure.md` expects: `***both***` is not slanted.
- **The known fault shows here:** after a sheet closes, the note is an empty text field until the next edit.

## 41: `run.sh`

Whole output: `a11y-mac-2/run-1.txt`, `run-2.txt`. 5,000 rows read twice in 8 and 9 ms. Footprint 231 and 232 MB. "no attribute of any element holds
the secret": yes.

## 44: may the selection be set from outside?

`a11y-mac-2/settable.swift` asks, and then also tries it, in the probes' own windows (`settable.txt`):

| | listed | settable | after focus and setting 1+2 |
|---|---|---|---|
| "Name" | yes | **no** | range 4+0 (its end) |
| "Password" | yes | **no** | range "not found"+0 |
| the note | yes | **no** | range 504+0 (its end) |

All questions answer with error 0. **Setting it answers error 0 as well and does nothing**, so a program that does not ask first is not told.
`AXSelectedText` and `AXValue` are not settable either; `AXFocused` is. Before a field has the focus its range is 9223372036854775807+0 (`NSNotFound`).

## 45: input methods

Run as written; each of the three commands ended with exit 2 (`ime.txt`):

```
com.apple.inputmethod.Kotoeri.RomajiTyping.Japanese is not switched on: nothing was changed
com.apple.inputmethod.Korean.2SetKorean is not switched on: nothing was changed
com.apple.inputmethod.SCIM.ITABC is not switched on: nothing was changed
```

Switched on are only the Australian layout and the character palette (`sources.swift`). No key was sent: afterwards Name holds its made-up "cafe" and
Password shows no value. Whether the three names are right is therefore still open.

## 44: the notes editor

`rich_tests` and `secret_residue_tests`: 24 of 24. `notes_window.sh`, once: exit 0, 22 lines of text without gaps, 504 units (`ax.txt`).

**The picture** (looked at; it stays in scratch, because it shows the owner's other windows too):

| Asked | Seen |
|---|---|
| slanted, bold, bold slanted differ | slanted and bold do. **`***both***` is drawn as a bold `*both` and a plain `*`: not slanted, two asterisks left** |
| `code` monospaced | yes, with its ground, in a line and in the fenced block |
| ticks, dots, rule, bar of the quotation | all there |
| Chinese, emoji | drawn, no boxes; `bätterý` whole |
| space above "A heading" | the heading's line begins 25 points below the top of the text area, which is the page's 20 and the heading's 5.6. Not compared with the Swift page |

On `***both***`: `two_of` in `note_text.blood` ends bold at the first `**`, so the first inner `*` is bold text and the last is left over. By reading, the Swift
app's pattern `(\*\*|__)(?=\S)(.+?)(?<=\S)\1` does the same; the Swift page was not run. If so it is no fault of the port, but the sample then shows no
bold slanted face at all, and that face is still unseen on a Mac.

**The known fault.** The script's window has no sheet, so a scratch copy of it got a button that opens one, and a counter of edits
(`window_sheet.diff`, `sheet_tree.swift`). Twice the same (`sheet-tree.txt`):

| | The note, as a screen reader gets it |
|---|---|
| at the start | `AXTextArea`, 504 characters |
| sheet open | not in the tree, only the sheet's button |
| sheet closed, 1.5 s later | **`AXTextField`, no value, 0 characters** |
| after one letter ("edits 1") | `AXTextArea`, 505 characters |

Its role changes as well as its text.

## Needs the owner

1. **Input methods (45).** Switch on in System Settings, Keyboard, Input Sources: Japanese (Romaji), Korean (2-Set), Chinese (Pinyin, Simplified). Then the
   three commands of `a11y.md` part 3 can run without anybody.
2. **The notes editor by hand.** Start SCRATCH/mac3/e35/notes/notes (made-up note; if it is gone, `notes_window.sh` builds it again):
   1. Compare the space above "A heading" on the first line with the same note in the Swift page.
   2. Click at the end of "a dot", press Enter: a new dot. Backspace at its start takes the mark away. Click the round box at "a box": it ticks. Cmd+Z undoes each. Inside
      "bold ones" type Option+E, E, and a word with a Japanese input method: both work, and the candidate window stands at the word.
   3. Cmd+F5 for VoiceOver: it says "text area"; go by letter, word and line; the marks are read as in the Swift; its cursor stands at the words, also after scrolling. Cmd+F5 again.
   4. In a long note hold a key down, here and in the Swift editor: which is smoother?
3. **`a11y-owner.md` B and C**, unchanged.

## Not run

Typing by input methods (above). `a11y.md` parts 4 and 5. The Swift page beside ours. Nothing was put on the general clipboard by these scripts.

## Files in `a11y-mac-2/`

`run-1.txt`, `run-2.txt`, `settable.txt`, `settable.swift`, `ime.txt`, `sources.swift`, `ax.txt`, `sheet-tree.txt`, `sheet_tree.swift`, `window_sheet.diff`.
Local paths are replaced.
