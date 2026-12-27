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

## Not shown yet

- That the model notices each kind of fault: broken copies of the app are to come. Until then a run without a fault says little.
- Memory, handles and time per step over many hours.
- Sharing with another person's device, bots and agents: no walk goes there yet.
