# The app walked by machine: what it reached and what it found

How it works and how to run it: `checks/walks/README.md`. Linux, no window, stand-ins for the Mac's services and the network. Nothing here is a run on a Mac.

## Faults found

| # | Found | Where | What | Test, red before | State |
|---|---|---|---|---|---|
| 1 | 2026-12-27, seed 36, one device with faults | `App.saved`, `App.share_uses` | With a disk that refuses, the same small save starts again at once and for ever (402 jobs in 200 turns), and Lock, which waits for saves, never comes: the vault stays open | `checks/walks/faults/full_disk_tests.blood`, 2 tests | open; a mend is proposed in `checks/walks/mends/full_disk.patch` |
| 2 | 2026-12-27, seed 100228, three devices | `setup_code` and `transfer_scanned`, `screens/scan.blood` 177 and 215 | The app ends (a trap) when a setup key that is typed or pasted, or a scanned QR code, has a character of several bytes across its tenth byte | `checks/walks/faults/setup_key_tests.blood`, 3 tests | open; a mend is proposed in `checks/walks/mends/setup_key.patch` |
| 3 | 2026-12-27, seed 1, one device, step 3,649 of one sitting | `draw_entry_row`, `screens/list.blood` 356, called by `draw_site` | The app ends (a trap) when a site with several accounts is opened while the list is short, as with a letter chosen, in a vault with more entries than the list has lines | `checks/walks/faults/site_page_tests.blood`, 1 test | open; a mend is proposed in `checks/walks/mends/site_page.patch` |

## Runs

| Day | Program | Walks | Steps | States | Ways between them | Faults |
|---|---|---|---|---|---|---|
| 2026-12-27, trial | main `9ad025c1` with mend 1 | 80 | 16,160 | 107 | 346 | 0 |
| 2026-12-27, 16 minutes on 3 cores | main `9ad025c1` with mend 1 | 671 | 133,208 | 163 | 628 | 1 (fault 2); 5 more signatures were the model's own mistakes, now corrected |

A state is the screen, the pages over it, the sheet and the menu. About 200 steps a second on 4 shared cores.
| 2026-12-27, 28 minutes on 3 cores | main `9ad025c1` with mends 1 and 2 | 1,122 | 225,230 | 174 | 727 | 0; one signature, 3 times, was the stand-in's: a dead program went on talking |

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

## Not shown yet

- Memory, handles and time per step over many hours: a tool is there (`walks.py stay`), a long sitting is not measured yet.
- `steps.py`'s memory check on sampled walks.
- Sharing with another person's device, bots and agents: no walk goes there yet.
- What the panels give: the stand-in for them mostly says that they were closed.
