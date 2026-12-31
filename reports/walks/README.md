# The app walked by machine: what it reached and what it found

How it works and how to run it: `checks/walks/README.md`. Linux, no window, stand-ins for the Mac's services and the network. Nothing here is a run on a Mac.

## Faults found

| # | Found | Where | What | Test, red before | State |
|---|---|---|---|---|---|
| 1 | 2026-12-27, seed 36, one device with faults | `App.saved`, `App.share_uses` | With a disk that refuses, the same small save starts again at once and for ever (402 jobs in 200 turns), and Lock, which waits for saves, never comes: the vault stays open | `blood/ui_app/tests/full_disk_tests.blood` | mended, `8e4ba34` |
| 2 | 2026-12-27, seed 100228, three devices | `setup_code` and `transfer_scanned`, `screens/scan.blood` 177 and 215 | The app ends (a trap) when a setup key that is typed or pasted, or a scanned QR code, has a character of several bytes across its tenth byte | `blood/ui_app/tests/setup_key_tests.blood` | mended, `5cc38fe` |
| 3 | 2026-12-27, seed 1, one device, step 3,649 of one sitting | `draw_entry_row`, `screens/list.blood` 356, called by `draw_site` | The app ends (a trap) when a site with several accounts is opened while the list is short, as with a letter chosen, in a vault with more entries than the list has lines | `blood/ui_app/tests/site_page_tests.blood` | mended, `4862725` |
| 4 | 2026-12-27, seeds 21015 (two devices) and 21020 (three) | `App.reveal`, `s.seen`: `.Reveal` in `state.blood` | A value that is revealed stays as it was when Reveal was pressed. After the login has a new password, by its form or from another device, the page shows the old one, or another past one, under the row's name; Copy gives the right one. The Swift app draws the entry's own value (`CopyRow`, Common.swift 240) | `blood/ui_app/tests/reveal_tests.blood` | mended, `adc5f94` |
| 5 | 2026-12-28, seed 700144, one device | `App.saving` (`saves.blood` 47), `drop_answer` (`groups/items.blood`) | A new file is saved, or photos are chosen, and Lock comes while they are being sealed: they are in no vault, nobody is told, and their sealed bytes stay on the disk. The Swift app seals and saves in one, and a save of the person's runs to its end there | `blood/ui_app/tests/lock_while_sealing_tests.blood`: the first 2, both red; the same steps with Lock after the sealing are green | mended, `e5cde20`, by the screens sessions; not walked again yet |

## Runs

| Day | Program | Walks | Steps | States | Ways between them | Faults |
|---|---|---|---|---|---|---|
| 2026-12-27, trial | main `9ad025c1` with mend 1 | 80 | 16,160 | 107 | 346 | 0 |
| 2026-12-27, 16 minutes on 3 cores | main `9ad025c1` with mend 1 | 671 | 133,208 | 163 | 628 | 1 (fault 2); 5 more signatures were the model's own mistakes, now corrected |

A state is the screen, the pages over it, the sheet and the menu. About 200 steps a second on 4 shared cores.
| 2026-12-27, 28 minutes on 3 cores | main `9ad025c1` with mends 1 and 2 | 1,122 | 225,230 | 174 | 727 | 0; one signature, 3 times, was the stand-in's: a dead program went on talking |

| 2026-12-27, two hours on 3 cores | main `3163f4a2` with mends 1 to 3 | 3,115 | 629,013 | 205 | 931 | 0; four signatures, all looked into: two of the model's, one by design as in the Swift app, one below |
| 2026-12-27 to 28, 1 h 52 min on 4 cores | main of that evening with the mend for fault 4 | 7,515 | 1,515,369 | 317 | 1,593 | 0; nine signatures, all looked into: mistakes of the model or its steps, or as the app is meant to be |
| 2026-12-28, 1 h 52 min on 3 cores | main before fault 5 was mended | 4,740 | 957,312 | 241 | 1,158 | 1 (fault 5) |
| 2026-12-28, 50 minutes on 1 core, with two people and the helpers | the same | 835 | 168,367 | 220 | 935 | none proven; three alarms, below |

Of the three alarms of the last run two are the model's mistake, not mended yet: "an agent changed what it was not given" (seeds 900019 and 900555, one device with faults). No agent had any access there; the disk was dead, the model
does not look then, and it took the person's own edit for the agent's. The third is **not judged**: seed 900750, two people, "B gives `plain 45`, and A does not find it". The site there is a text with a space in it, which is no host.

The two-hour run of 3,115 walks reached 36 of the 54 pages, forms and sheets that a state can name. Not reached: reused, "same password as", a member's page, a bot's two pages, a file's form, a folder's rename and deletion, Remove a passkey, Add a code to,
photos, stop sharing, leave, import, an agent's two sheets, a bot's ask, a co-signer.
The run after it reached 42. Not reached: "same password as", a member's page, a bot's two pages, Remove a passkey, Add a code to, stop sharing, leave, an agent's two sheets, a bot's ask, a co-signer.

Since 30 December the walks go with every landing that touches what they reach. On Blood 0.0.27, 4 cores, one and two people, with bad networks and reads that fail:

| Day | Program | Walks | Steps | States | Ways between them | Faults |
|---|---|---|---|---|---|---|
| 2026-12-31, 40 minutes | held-saves `3b026b80d` | 1,760 | 354,712 | 267 | 1,281 | 0; one hang, a picture |
| 2026-12-31, 10 minutes | held-saves `ace0739da` | 320 | 63,877 | 183 | 757 | 0; one hang, pictures |
| 2026-12-31, 16 minutes | ended-saves `7c97fdcba` | 430 | 85,553 | 186 | 797 | 0; two hangs, pictures |
| 2026-12-31, 30 minutes | build 4435, `78f03d898`, with the viewer of whole files | 1,070 | 214,474 | 257 | 1,119 | 0; three hangs, pictures; "LOST", the model's mistake: the owner had changed that login and then deleted it |
| 2026-12-31, 13 minutes | ended-saves with 4436, `8ec56976f` | 440 | 88,775 | 189 | 803 | 0; "could not be read, and is gone", the model's mistake: one way could not read a save that another had sent |

A "hang" is a step over 60 s. All of these were keys being hidden in pictures: 15 to 94 s each on this machine, and 293 s until a picture of a code is refused; the app
does it beside the window, the walker in the step itself. Each such walk came to its end when it was walked alone. Hangs are named by their step since.

By reading, on the way, and not by a walk: `log_size` of build 4435's candidate asked a log two questions, and with many records coming in between them on another thread the
app would have stopped (`integer_overflow`). Mended before the build (`a65fd0300`), with a test of two threads.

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

## Two people, and the helpers (since 2026-12-28)

Two people with a vault each: one shares, the other's Get is asked for every login of the first. It may find what was given at some time and nothing else; after both have talked, all that is given now and no more.
At the door: the browser's extension, an agent, a bot, a link with a code. None is told a password where the person said no, or that was not ticked; an agent changes only what it was given; every ask is answered.

Debug builds, up to 70 seconds a copy, on 4 cores beside other runs. The unbroken app was walked beside each copy, and an alarm that it gave too was not counted; for the two copies of sharing that happened once each, a mistake of the model that is mended:

| Broken | Noticed after |
|---|---|
| another person is given what is not shared | 4 walks |
| another person's device keeps what it was given at first | 4 |
| the browser is told whatever the person says | 4 |
| a bot is given all it asked for | 20 |
| an agent's access is to more than was ticked | 24 |
| a helper's ask is dropped | 4 |

The first release run of two people, 375 walks and 74,996 steps, was stopped: each of its alarms was looked into, and all were mistakes of the model or as the app is meant to be. It counts as a trial. New pages reached by then:
"same password as", a member's page, stop sharing, leave, Add a code to, an agent's access, a bot's ask.

## Tools

Blood 0.0.23, the stock seed compiler: `blood-0.0.23-linux-x86_64.tar.gz` of the releases of `anomalyco/blood` (tag `v0.0.23`), SHA-256 `22bc7b4896607dfc0d69dab91db54416b94367b81646e77d12054f682866ec9a`.

## Next (as of 2026-12-28)

1. Judge seed 900750 (`walker many 900750 1 200 4`, with the walker of `308a98c`).
2. `World.given_only`: hold an agent's step against what the vault held just before it, not against the last look.
3. Walk main with fault 5 mended, seed 700144 first, then at volume with two people and helpers: 835 walks are few.
4. All broken copies in one pass again: the 32 old ones have not been walked since two people and the helpers came in.
5. A bot's two pages, Remove a passkey, a co-signer, the SSH agent, an agent's rotation to its end.
6. How much of the growth in one long sitting is the app's own.

## Not shown yet

- SSH's agent, a co-signer, accounts of one Mac that share: no walk goes there. A bot is a member in the vault and its asks, not a program at the other end; what it is sent is not opened, but what the vault says it may use is checked.
- An agent's rotation as a whole, with the site's page filled in: walks start one, and do not finish it.
- A disk that hangs under the program itself: the walker holds the worker instead, and asks that Lock comes within 8 s of its clock.
