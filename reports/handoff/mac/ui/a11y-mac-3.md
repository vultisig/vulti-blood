# Accessibility, third run (queue entry 58)

2026-12-27, 15:38 to 15:49 +04, the Mac session. Apple M5 Max, macOS 26.6. Toolkit `d07d9792`, vulti-blood main `ba87df64`, both unedited. VoiceOver off, no setting changed. Not committed.

## Outcome

| Asked | Answer |
|---|---|
| `run.sh` | **24 yes, 0 NO** (24 expected) |
| The selection can be set from outside: Name | **Yes, and it works**: asked for 1+2, got 1+2 |
| The same: the note | **Yes, and it works**: asked for 1+2, got **2+1**. The note begins with `# `, a mark that is not shown; my reading is that the selection moves off it |
| **The same: Password** | **It says "settable: yes". It should say no.** Setting answers error 0 and does nothing |
| The note right after a sheet closes | **Whole**: `AXTextArea`, 504 units, before any edit. The fault of run 2 is gone |
| `notes_ax` | **5 PASS**, "all passed", 22 lines without gaps |

- **Password gives nothing away:** 0 characters, no value, range "not found" before and after. Only the promise is wrong: a program that asks first is told it may select there.
- After the sheet, one posted letter and a second one: 505 and 506 units, still an `AXTextArea`.
- While the sheet is open the tree holds only the sheet's button.
- `AXSelectedText` and `AXValue` are not settable on any of the three. As before.

## The notes editor's picture

Taken of that window alone; `notes_window.sh` as written photographs the whole screen and uses System Events, so I ran its steps without those two lines.
Slanted, bold, struck, code, dots, tick, number, bar, rule, Chinese and emoji are right. **`***both***` still shows as a bold `*both` and a plain `*`**, as in run 2.

## Tests

`mac_a11y` 2, `a11y_reach` 23, `ime_compose` 19, `a11y_rest` 1, `rich` 15, `rich_a11y` 7: all passed. `mac_smoke_tests`: 8 of 9 (`system-mac-7.md`).
Reading 5,000 rows twice took 8 ms. Footprint 226 MB.

## Not run, and what needs the owner

- Input methods: not run again; in run 2 no Japanese, Korean or Chinese source was switched on, and I change no setting.
- VoiceOver: on a change of page, in the note, with a sheet over it.

`a11y-mac-3/`: outputs. The programs are those of `a11y-mac-2/`.
