# The watch's screens in the iPhone app

2026-12-30, branch `vulti-wip/watch-screens`, over `vulti-wip/watch-phone-ios`, with main d1c40a5d and `vulti-wip/picture-alone` bcd60b09 in it. The models are release 26.9's `CosignerModel.swift`, `CosignOwner.swift`, `CosignPhone.swift`, `EmergencyViews.swift`, and the unlock and code rows of `AppModel.swift` and `RootView.swift`; every text is one of its catalogue. No cryptographer has reviewed the core, and no key handling, format or random number was changed. **Nothing here ran on a Mac, a simulator, an iPhone or a watch.**

## What a person sees

| Where | What |
|---|---|
| Add device, with a watch paired that does not help the vault yet | Apple Watch, Phone or computer, Cancel. Without one, as before |
| Adding | a check of the person; then the second member: the key in hand, else a linked device, asked with nothing to do on it, else a code for that device to scan; then "Install Vulti on your watch", "Open Vulti on your watch" or "Answer on your watch", whichever is true at the moment; "{0} added" |
| Unlock, before the code shows | "Asking {0}", 3 s at most, for the vault and the decoy alike; "Unlocked with {0} (UWB)" for 0.7 s; else the code for the other device |
| A vault on one device that has a watch | the name first and not the key. With no answer: Try again, Scan code, Use a picture key, Cancel. Opened by its watch, the list's foot says so |
| Add device, new keys or Remove there | it locks, asks for the code ("Adding a device needs it"), and goes on when the code has opened it |
| The same in a vault with a picture and no code (decision 83; not in the released app) | the picture key's page and not "Scan your code"; no Scan code where the watch does not answer |
| A login with a code, in a locked Get | "Asking {0}…" with nothing to press, then the code, "from {0}" |
| Settings | "Add again" on a watch that a key change left out, beside Remove |
| The vault's other device, when it scans that code | "Adding a co-signer", then "{0} is a co-signer" |

A Mac, Linux, Windows and the web app have no watch: nothing new shows there, but for the last row.

## Where it is

| File | |
|---|---|
| `blood/ui_app/screens/d_watch.blood` | new: all of the above |
| `blood/ui_app/core/watch_host.blood` | moved from `ios/ui_shell`, with its tests: the watch is a part of the app's state now (`s.system.watch`). `ios/ui_shell/watch_out.blood` keeps the calls into `WatchSeam.m` |
| `ios/ui_shell/entry.blood` | the watch's clock is set before each round, and a round comes when the watch has said something |
| Hooks of a line to a few in `blood/ui_app` | `flow`, `state`, `work`, `jobs`, `groups/system`, `groups/sharing`, `core/auto`, `screens/`: `d_cosign`, `d_export`, `devices`, `list`, `restore`, `scan_asks`, `split_codes`, `way_in` |

## Run, on Linux

Compiler: the fork's 0.0.25 (`f81cf33e`, SHA-256 `901550667b71c4a2…`), std of `f29d7ce1`.

| | Result |
|---|---|
| `tests/d_watch_tests.blood`: two devices, their files and link, and a watch over the real core: each of the three second members; the three waiting pages; a silent linked device; Cancel on each side; unlocks of the vault and the decoy, by both radios, refused, silent, cancelled, out of reach; a locked Get's code; the code first, then what wanted it; added again; leaving | 6 of 6 on main d1c40a5d; 7 of 7 with picture alone, the seventh for a vault that has a picture and no code; 8 of 8 with the watch session's, for a scan in the decoy vault |
| `watch-broken.py`: 44 places broken one at a time, all in one program, with every test for each | 44 of 44 caught, with picture alone. The first round, of 41, caught 40; one more check caught the last |
| The files of the app's tests nearest to it (18 more), on main d1c40a5d, before picture alone | 131 tests: 130 passed, 1 stopped at its 30 s while other builds ran (`scan_asks`: "Export and Add device say it before they lock"); alone it passes, in 15.7 s |
| 14 more files of the app's tests, on the merge before that | 66 of 66 |
| **Not run by me: the rest of the app's tests.** One program of all of them made no end here in 100 minutes with this compiler | the gate before main runs them |
| `watch_host_tests.blood` in the cut workspace (`ios/ui_shell/check/watch.sh`) | 4 of 4 |
| The whole iPhone app as a library, not linked | simulator 42,180,328 bytes, phone 42,285,696; without this branch 41,764,040 and 41,627,376. Before picture alone |
| `words.py`, `names.py`, `disks.py`, `symbols.py` | clean: no text without its ten languages |

The test's watch joins, unlocks and gives a code over the real core with keys of its own. That the released watch app's own Swift talks with this engine is `checks/watch/phone.sh`, not run again here: the engine is unchanged.

## Not there

1. Setup's "This device, a watch and a QR code" with its three pages. Decision 83 leaves a phone with a watch as it is, and one-device setup is being changed by another session.
2. The parts for a watch after a key change. A watch that is left out is added again.
3. The tap that a finished code gives on the released iPhone.
4. A watch is asked from the main thread: the core's part of an unlock and of a session run between two frames. How long that takes on a phone is not known.

## For the queue, once a watch can be installed

Test vaults only; both apps in front, the watch on the wrist and unlocked.

1. One-device vault opened with its key: Add device, Apple Watch. Each of the three waiting pages, by closing the watch app and by a watch without it. Cancel on the watch, then on the phone.
2. Lock, Unlock, the name: which radio, and the seconds until the list. More than 3 m away: the code within about 3 s.
3. A locked Get of a login with a code: the code against another authenticator's.
4. Opened by the watch: Add device asks for the code and goes on.
5. A new vault with its picture alone: add the watch, lock, unlock with it; then Add device asks for the picture.
6. Two devices: add the watch with an open link, and without one by a scan.
7. The same name typed wrong: it opens the decoy, by the watch, and looks the same.
