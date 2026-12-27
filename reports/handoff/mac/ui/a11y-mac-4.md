# Accessibility, fourth run (queue entry 83)

2026-12-27, 18:09 to 18:36 +04, the Mac session. Apple M5 Max, macOS 26.6. Toolkit `a280c9a6`, vulti-blood main `067e96f7`, both unedited but for the app copy's own name, ids and network type (`renamed-copy.diff`).
VoiceOver off, no setting changed. Builds at `nice -n 19`, 4 jobs. Not committed.

## Outcome

| Asked | Answer |
|---|---|
| Compiles | **Yes, no error and no warning**: the three Objective-C files, the app, the probes |
| `run.sh` | **24 yes, 0 NO**, as this afternoon |
| `mac_smoke_tests` | **8 of 9** (entry 80 had 9 of 9 at `4c2c2f58`). `glyph_budget` fails, 3 of 3, and at `a350b25c` too, 3 of 3: the known fault of `system-mac-6.md`, not of this branch |
| (1) The selection can be set from outside | **Name yes, the note yes, Password no.** Mended |
| (2) Focus after a sheet | **Search has it again, 5 of 5.** After a password nothing has it, **9 of 9**, and Tab goes to the first control |
| (3) Return held on a button that opens a sheet | **The button is pressed once, 6 of 6. But the first repeat presses the sheet's Done: the sheet opens and shuts after half a second** |

The branch does what it promises. The last line is not new (`a350b25c` does the same), but a person sees a sheet flash up.

## 1. The selection

| | Settable | Asked for 1+2 | Characters |
|---|---|---|---:|
| Name | yes | got 1+2 | 4 |
| the note | yes | got 2+1, as in run 3 | 504 |
| Password | **no** (run 3: yes) | error 0, nothing happens, no range | 0 |

`AXSelectedText` and `AXValue` are settable on none, as before. `notes_ax`: 5 PASS, "all passed".

## 2. The focus, by the accessibility tree

`AXFocusedUIElement`, in the app over a test folder. Search had the focus before each sheet.

| The sheet | Tries | While open | After it closed |
|---|---:|---|---|
| Settings, Escape | 5 | the window | **Search**; in a further try two letters typed then went into it |
| the same at `a350b25c` | 3 | the window | the window: the focus was lost |
| New login, "Username" had the focus, Escape | 3 | | Search |
| New login, a password being typed, Return saves, four more letters | 3 | the password | **the window; no element says focused** |
| the same, closed by the interface (Cancel) with no key, four more letters | 3 | the password | the same |
| the same, Escape | 3 | | the same |

- **Then Tab goes to "Lock"**, the first control, 9 of 9. Shift+Tab from there goes round to the end: "Add" after two, 9 of 9.
- **The four letters did not land in Search:** it held 0 characters at the next look, 3 of 3.
- No sheet with a password in it closes with nobody's doing, so "closes by itself" is the row with Cancel pressed by the interface.
- "The window" is what a Mac says when nothing in it has the focus. What VoiceOver then says is for a person.

## 3. A held key

One key-down, half a second, 45 repeats at 30 a second, the key-up. "Opened" counts how often the sheet appeared, looked at 150 to 900 times a hold.

| | Blood `a280c9a6` | Blood `a350b25c` | Swift test build |
|---|---|---|---|
| Return held on Settings, Inbox | **opened once, gone at 0.52 s**, 6 of 6 | the same, 4 of 4 | **nothing opens**, 6 of 6 |
| Space held on the same | opened once, stays, 6 of 6 | the same, 4 of 4 | opened once, stays, 6 of 6 |
| Return held on the sheet's Done | closes once, not opened again, focus on the button below, 6 of 6 | closes once, 4 of 4 (no focus came back) | with the sheet open: closes once, 6 of 6 |

- **Why the sheet shuts:** the guard of `16bb2599` is on the button with the focus. The sheet's own Return (`v.key(.Enter ...)`) also takes a repeat.
- **The Swift sheet takes a repeat too:** repeats alone, with no press first, close it 6 of 6. It does not flash because **in the Swift app Return does not press a button that has the focus; only Space does.**
- So there are two differences to decide on: Return presses a focused button in Blood (row 23 says nothing of it), and a held Return then runs on into the sheet. Not letting a repeat run a key binding that
  was not there at the press would end the flash. I read and measured this, I did not try a mend.
- I did not look for a sheet where a held Return would do more than close it. A form whose Return saves is worth a thought.

**How the keys were sent, and a trap:** a repeat posted from outside (`CGEventPostToPid` with the repeat flag) **never reaches the program** on macOS 26.6 (`keyrx.m`: 0 of 5). My first rounds showed "opened once and stays" for that
reason alone; they are thrown away. The table is from `keykit.m`, a small library in my own copies that posts the events inside the program and counts them: 46 came, 45 of them repeats, in each hold. As a check, Delete held with 12 repeats took 13 letters.

**The Swift build** is the experiment's scratch build (own bundle id, sandboxed, a new made-up vault). It was not the active program and had no key window. Space worked all the same, but whether Return would press the
focused button in an active window is **not shown**. `-AppleKeyboardUIMode 2` was given on its command line for that run alone, so that buttons can have the focus.

## Tests

`mac_a11y` 2, `a11y_reach` 23, `ime_compose` 19, `a11y_rest` 1, `rich` 15, `rich_a11y` 7, `focus_back` 15, `system_host` 12, `window_host` 31, `mac_shell` 28: all passed. Reading 5,000 rows twice took 8 ms. Footprint 225 MB.

## Needs the owner

1. **VoiceOver on (Cmd+F5), cursor in Search, open Settings, Escape:** does it say Search again?
2. **New login, type a password, Return:** what does it say and where is its cursor? Nothing has the keyboard then. Tab: does it say "Lock"?
3. **VoiceOver in the Password field:** no offer to select, never a letter or a number of letters.
4. **Hold Return on Settings**, reached with Tab: does the sheet flash up and go? The same in the Swift app, in front, with Keyboard navigation on if it is already.
5. A word on section 3: should Return press a focused button at all?

## Not run, and what stays

- VoiceOver, real keys from a hand, input methods, the released app.
- **My app copy came to the front when it started**, though it should not have: three starts of the new one and one of the old, about 18:11 to 18:28. The probes may have too. At about 18:16 its window went off the screen for some minutes; I waited.
- Builds and tests ran until about 18:25 beside the agent that measures memory.
- Deleted: my copies' folders, caches and settings ("Vulti Blood Reach", and "Vulti Blood Drag" of entry 79, which I ran again), and the Swift build's vault. No keychain item under their names. Left: `SCRATCH/mac3/e83`, the worktree `blood-fork-wt/ui-a11y-a280`.

`a11y-mac-4/`: outputs and programs. In them SCRATCH, DEV and HOME stand for local paths.
