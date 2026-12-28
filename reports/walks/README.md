# The app walked by machine: what it reached and what it found

How it works and how to run it: `checks/walks/README.md`. Linux, no window, stand-ins for the Mac's services and the network. Nothing here is a run on a Mac.

## Faults found

| # | Found | Where | What | Test, red before | State |
|---|---|---|---|---|---|
| 1 | 2026-12-27, seed 36, one device with faults | `App.saved`, `App.share_uses` | With a disk that refuses, the same small save starts again at once and for ever (402 jobs in 200 turns), and Lock, which waits for saves, never comes: the vault stays open | `blood/ui_app/tests/full_disk_tests.blood` | mended, `8e4ba34` |
| 2 | 2026-12-27, seed 100228, three devices | `setup_code` and `transfer_scanned`, `screens/scan.blood` 177 and 215 | The app ends (a trap) when a setup key that is typed or pasted, or a scanned QR code, has a character of several bytes across its tenth byte | `blood/ui_app/tests/setup_key_tests.blood` | mended, `5cc38fe` |
| 3 | 2026-12-27, seed 1, one device, step 3,649 of one sitting | `draw_entry_row`, `screens/list.blood` 356, called by `draw_site` | The app ends (a trap) when a site with several accounts is opened while the list is short, as with a letter chosen, in a vault with more entries than the list has lines | `blood/ui_app/tests/site_page_tests.blood` | mended, `4862725` |
| 4 | 2026-12-27, seeds 21015 (two devices) and 21020 (three) | `App.reveal`, `s.seen`: `.Reveal` in `state.blood` | A value that is revealed stays as it was when Reveal was pressed. After the login has a new password, by its form or from another device, the page shows the old one, or another past one, under the row's name; Copy gives the right one. The Swift app draws the entry's own value (`CopyRow`, Common.swift 240) | `blood/ui_app/tests/reveal_tests.blood` | mended, `adc5f94` |

## Runs

| Day | Program | Walks | Steps | States | Ways between them | Faults |
|---|---|---|---|---|---|---|
| 2026-12-27, trial | main `9ad025c1` with mend 1 | 80 | 16,160 | 107 | 346 | 0 |
| 2026-12-27, 16 minutes on 3 cores | main `9ad025c1` with mend 1 | 671 | 133,208 | 163 | 628 | 1 (fault 2); 5 more signatures were the model's own mistakes, now corrected |

A state is the screen, the pages over it, the sheet and the menu. About 200 steps a second on 4 shared cores.
| 2026-12-27, 28 minutes on 3 cores | main `9ad025c1` with mends 1 and 2 | 1,122 | 225,230 | 174 | 727 | 0; one signature, 3 times, was the stand-in's: a dead program went on talking |

| 2026-12-27, two hours on 3 cores | main `3163f4a2` with mends 1 to 3 | 3,115 | 629,013 | 205 | 931 | 0; four signatures, all looked into: two of the model's, one by design as in the Swift app, one below |
| 2026-12-27 to 28, 1 h 52 min on 4 cores | main of that evening with the mend for fault 4 | 7,515 | 1,515,369 | 317 | 1,593 | 0; nine signatures, all looked into: mistakes of the model or its steps, or as the app is meant to be |

The two-hour run of 3,115 walks reached 36 of the 54 pages, forms and sheets that a state can name. Not reached: reused, "same password as", a member's page, a bot's two pages, a file's form, a folder's rename and deletion, Remove a passkey, Add a code to,
photos, stop sharing, leave, import, an agent's two sheets, a bot's ask, a co-signer.
The run after it reached 42. Not reached: "same password as", a member's page, a bot's two pages, Remove a passkey, Add a code to, stop sharing, leave, an agent's two sheets, a bot's ask, a co-signer.

## Looks odd to a person, for the owner

- A login has a save that waits for approval, made while the device was locked. Its page, Delete: the login does not leave the list, since the save that waited becomes a login in the same turn, with its own password. The real Rust core does
  the same, run with this history on 2026-12-27 at `3f6bfc16` and at v26.9, to the same entry id. So it is right here, and stays.

## One sitting, many hours

| | |
|---|---|
| The real program, one vault opened, looked at and locked again and again, the vault as it was | 45,040 kB after the first cycle, 45,100 after the 35th; 5 threads; 5 or 6 handles (`cycle.py`) |
| The walker, one device, 64,000 steps in 1 h 53 min | from 95 MB to 365 MB; 3 handles, 5 threads, throughout; from 15 ms a step to 154, beside other runs on the same cores |

The second grows with its vault, which only gets larger, and with what the model remembers; how much of it is the app's own is not measured.
Memory after Lock (`memory.py`, the real program): 24 walks, 5,537 steps, 182 passwords, 385 searches, none left. A copy that keeps passwords on purpose is noticed.

## Whether the model notices

`checks/walks/broken.py` breaks one thing in a copy of the app and walks it, up to 100 seconds on 4 cores. 2026-12-27: the whole app quiet over 120 walks, and all 12 copies noticed.

| Broken | Noticed after |
|---|---|
| a refused write is said to have gone well | 64 walks |
| a save while locked is not written | 4 |
| Lock leaves what was typed | 4 |
| Lock leaves the page that was open | 4 |
| an edit keeps the old password | 4 |
| opening a page changes the login | 4 |
| Delete takes the wrong one | 4 |
| a text is cut inside a character (fault 2) | 92 |
| a refused save starts again at once (fault 1) | 4 |
| what a linked device sends is not taken in | 4 |
| the saves of a locked device are taken and dropped | 4 |
| a change is not told to the linked device | 4 |

Four walks run at once, so 4 is the least there is. The first pass missed three of these: the refused write, the wrong Delete and the cut text. The model and the choice of steps were made stricter for them;
**the runs in the table above this were made before that, and would have missed such faults.** Two other copies of that pass broke nothing that can be seen (memory after Lock is `steps.py`'s; the core rebuilds past passwords by itself) and were replaced.

The twenty copies of the screens sessions (`checks/walks/broken/b`) are harder. Up to 100 seconds each, on 4 cores:

| The model | Noticed |
|---|---|
| of the two-hour run | 2 of the 19 that could be tried |
| on the evening of 2026-12-27 | all 20: 18 by the walks; `04-list-stale` in a form that fits main as it is now, by the walks; `20-note-after-lock`, which nobody can see on the screen, by `memory.py` |

After the long run's mistakes were put right, which loosened several rules, all 32 copies (12 of ours, 20 of theirs) were walked again in one pass on 2026-12-28, the whole app quiet over 128 walks: 30 noticed. Missed were the text that is cut
inside a character, noticed after 16 walks since the walks type such texts into a setup key too, and `20`, which is `memory.py`'s.
**A count on the way there was wrong and is not used:** it said 19 of 20, but eleven or more of those were one false alarm of the model, which the unbroken app gave on the same walk. Since then an alarm counts only where the
unbroken app is quiet on the same walk, and that showed further mistakes of the model.

## Not shown yet

- Sharing with another person's device, bots, agents and helpers: no walk goes there.
- A disk that hangs under the program itself: the walker holds the worker instead, and asks that Lock comes within 8 s of its clock.
