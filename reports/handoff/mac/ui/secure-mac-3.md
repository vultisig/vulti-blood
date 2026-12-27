# Secrets on a Mac, third run (`secure.md` parts 6 to 10; queue entries 62 and 67)

2026-12-27, 15:01 to 15:58 +04, the Mac session. Apple M5 Max, macOS 26.6. Toolkit `d07d9792`, vulti-blood main `ba87df64`, both unedited. The fork's Blood 0.0.23 (`#a6b7e1c4`).
Made-up passwords only. **The clipboard itself was never read or written:** all copies went to a private test pasteboard. Not committed.

## Outcome

| Asked | Answer |
|---|---|
| `probe.sh check` | **46 PASS, "all passed", twice** (46 expected) |
| An emoji posted as two events; U+F8FF; U+E000 | **All kept, 10 of 10.** The first two were lost in run 2 |
| Is the typed password's copy on the stack gone after Lock? | **No, if one event brings the whole text.** It lies on the stack of **`com.apple.NSEventThread`**, the system's own. Our thread's stack is clean |
| The note after a sheet | whole, at once (`a11y-mac-3.md`) |
| Copy and cut of a revealed password | work, concealed, gone after their time. Behind dots both are refused |
| Lock while covered or minimised | **the password never comes back into view**, 0 of 2,501 pictures |
| `motion.sh` / `motion.sh broken` | 35 of 35 / **7 of 8 noticed** |

## Posted keys

| Text | Toolkit's field | `NSSecureTextField` |
|---|---|---|
| 12 letters, 20 at once, accents, emoji either way, `e` with a combining accent | whole | whole |
| with U+F8FF; with U+E000 | 10 of 10 | 10 of 10 |
| with U+F716 | 9 of 10, that one lost | **9 of 10, the same** |
| half an emoji alone, then letters (first half; second half) | the half is lost, the 9 letters stay | **keeps the half: 10 units**, and then cannot be written as UTF-8 |

So U+F716 needs no change. The half character differs, and ours is the safer: Apple's field ends with a text that has no valid bytes. By hand, Option+Shift+K was not tried.

In `posted-ours.txt` and `posted-apple.txt` the two half-character lines show 0: I had called my program wrongly. The `-b` files hold the right runs.

## What stays in memory after Lock

An event of 16 letters at once, three runs, and once more with no user name so that nothing else could be mistaken for it:

- Held: one copy as UTF-8 in the locked page, one as UTF-16 on a stack.
- 2 s and 25 s after Lock: 0 as UTF-8, **1 as UTF-16**, all four runs, on `com.apple.NSEventThread`.
- One event a letter: 0 and 0. A keyboard types that way; programs that type for a person may not.

`left-thread.diff` is the change to the search program that names the thread.

## Copy and cut (part 7)

The probe does not call `let_copy`, so I added that one line in a scratch copy. What it reports about the test pasteboard:

| | Characters there | Marked |
|---|---:|---|
| Cmd+C and Cmd+X behind dots | another program's 4 stay | - |
| Cmd+C revealed | 10 | concealed, transient |
| 4.2 s later (set to 4 s) | 0 | |
| Cmd+X revealed | 10, and the field is empty | concealed, transient |
| 4.2 s later | 0 | |

## A lock that nobody sees (part 10)

The secure probe with a revealed password, filmed as that window alone; Lock pressed by accessibility. Twice covered by a window of mine, twice minimised:

- The last picture with the password came 52 to 68 ms after Lock, the first without it 9 ms later, still hidden.
- After coming back: 716, 559, 590 and 636 pictures, **none with the password**. A third round's stills, looked at: the empty field each time.
- **A limit:** a film runs meanwhile, and macOS may keep a filmed window drawing when it would let a hidden one rest. Run 4 found stale text in covered windows (605 ms).
- The real app was not tried this way: a page with a revealed password has no Lock button.

## Tests

- `rich` 15, `rich_a11y` 7, as expected. **`secret_residue` 12**, all passed; `secure.md` says 10, so its number is old. `lock` 6.
- `motion.sh broken`: **"FAIL forgets-too-late: not noticed"**. That line of `window/forget.blood` can be taken out and no test sees it. The other seven are noticed.
- 300 letters at once arrive in 2.5 s.

## Not run

- Part 9, what the fields cost against AppKit: no time for a quiet series.
- A search of memory after Lock with a sheet open over the note.
- `probe.sh check` for a copy that outlives the program was run only as it stands, on the test pasteboard.

## Needs the owner

1. A revealed password copied and cut by hand in the app and pasted elsewhere; a clipboard manager does not list it; gone after a minute; also after quitting.
2. A key of several lines on an item's page: select, copy.
3. Lock while hidden, then the small picture in the Dock and Mission Control. The same in the Swift app.
4. Option+Shift+K typed by hand.

`secure-mac-3/`: outputs and programs.
