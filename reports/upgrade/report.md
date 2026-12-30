# Released versions and Blood: across, together, in place

2026-12-30. The owner's rule: "Nothing a released version stored may become unreadable." Linux, test vaults only; no Mac, phone or watch, nothing over the public relay. An experiment: no cryptographer has read the ports.
The runs of the app marked * are of the branch on main efc0f2f7; they are being repeated on 6b5499ef. Released 26.6, 26.7, 26.8 and 26.9 ran as themselves: their Rust core and Kotlin engine, built from their tags, unchanged. "The app" is `blood/ui_app`, a process of its own. How to run it again: `checks/upgrade/README.md` on `vulti-wip/review-upgrade` (a70cc081), where the mends below are too. **Without that branch the rows marked * are red on main.**

## (a) The separate apps (decision 73)

**A vault moves across and back** (`move.py`; 69 entries of every kind, 11 files). 27 checks for each version:

| | 26.6 | 26.7 | 26.8 | 26.9 |
|---|---|---|---|---|
| Backup, emergency code and picture key of the released version, restored in the app; new keys made there; 23 of 23 logins as they were typed | yes | yes | yes | yes |
| The app's backup, code and picture, restored in the released version: 80 values the same, 0 not, 1 new (made in the app) | yes | yes | yes | yes |
| Add device: the app joins the released vault; two unlocks, a login made on each side arrives at the other | yes | yes | yes | yes |
| Add device: the released version joins the app's vault; the same; 80 values the same, 0 not, 5 new | yes | yes | yes | yes |
| * Files cross while both are open: 11 of 11 | yes | yes | yes | yes |
| Checks | 27 of 27 | 27 of 27 | 27 of 27 | 27 of 27 |

**One vault, a released device and the app**, each way of reaching (`reach.py`, app at b156039d): local network, a kept Tailscale address, tailcat; the codes shown by the app 9 of 9 for each version, by the released device 8 of 8.

**Large vaults** (`large.py`: Add device, then two unlocks, a login made on each side):

| Logins | A summary, bytes | Main at b156039d | Main at 38888b7a | * With the branch |
|---|---|---|---|---|
| 7,000 | 476,194 | | 7 of 7 | |
| 8,200 | 556,594 | 7 of 7 | 5 of 7 | 7 of 7 |
| 10,000, with 26.9 | 677,194 | 3 of 7 | 3 of 7 | 7 of 7 |
| 10,000, with 26.6 | | | | 7 of 7 |

Two released devices sync 10,000. They send a **sketch**, some 14 bits a record, where the app sent a summary that names every record; the app now does as they do. `message_piece` was no way out: a released device passes it over. Main at 8aa6c2dc sends pieces only to who reads them, which should mend the row of 8,200 by itself; that was read, not run. A held save (`vulti-wip/held-saves`) was not run beside a released device.

**Side by side on one device:** by reading alone (`reports/production/identifiers.md`). Not run.

## (b) In place, and back (decision 74): kept, tested, built into nothing

A released version's own store, opened by the app where it lies, a login added, and opened by the released version again (`app.py`). Compared: 69 of 69 entries, 23 of 23 logins in the app; 87 to 89 values back in the released version.

| Store | States | Before | * With the branch |
|---|---|---|---|
| Apple's names, app folder and app group (laid out by us from the released engine's bytes; no Swift ran) | flat, without `roster.count`, `homes/0`, two vaults, `homes/1` alone, a late save, slots set aside, a second vault never opened, one half removed, one half made; and a move that was cut short, which must be refused with nothing written | a vault never opened, half removed or half made shut the whole device out | 148 of 148 checks, four versions |
| The released desktop app's own store (`DesktopStore.kt`, unchanged, wrote it): Windows and Linux | flat, a save made while locked, `homes/0`, two vaults, cut short | nothing opened | 43 of 43 |

What of it is sound: the bytes, the names, every state of the homes above, and the way back. What is not shown: Android's keystore, hardware keys, Swift's own files, the app lists of a real installation (`for-devices.md`). `core/released.blood` is called by no build.

**The move into the app group** left a whole older vault behind, which Delete vault did not reach. Mended: the originals go once the copy was opened, and with Delete vault; not before the note that everything was copied. Tested on Linux over the same folders (three cases); the copying itself is Objective-C and was not run. The quick key's old keychain item stays: removing a key is not this session's to decide.

**Two vaults on one device.** Released with two homes: the one in front opens, the other is untouched, byte for byte. A second vault made by the app beside a flat one (`second-vault/`) is not seen by the released app, which moves the flat one into `homes/0`; the app finds both after that, and changes between them (`tests/places_tests.blood`).

## The core

100 vaults of each version (seeds 301 to 400), opened, compared, changed 60 times, given back, changed 20 times, opened again; core of main b156039d:

| | 26.6 | 26.7 | 26.8 | 26.9 |
|---|---|---|---|---|
| Compared | 119,012 | 119,106 | 118,607 | 118,782 |
| Wrong | 0 | 0 | 0 | 0 |

Stories over cut connections, 4 rows of 75: 79,667 compared, 0 wrong. Passkeys, backups, members, picture keys: 9,992, 0 wrong. 10,000 logins: 63,198, 0 wrong. Random schedules of two and three devices, a released version and Blood among them, 4,000: 3,984 ended as they must, 16 did not; what those are is with the coordinating session.

The core of today's main, 6b5499ef: 50 vaults of each version, seeds 401 to 450: 26.6, 26.7 and 26.8: 177,448 compared, 0 wrong; 26.9 still runs.

**Addresses.** After a setup or Add device shown by the app, the others had no relay address of each other until a first unlock on one network or by a scanned code. Mended on the branch: the released messages' own `tc` and `tcs`. By tests of the app alone; the run beside a released device comes with the next build.

## Can the checks fail?

16 mistakes put into the app, one at a time (`broken_app.py`): 16 of 16 seen by its tests. 11 put into the core on 27 December (`broken.sh`): 10 of 11 (`at-9ad025cc.md`). And every row above marked * was red before its mend.

## Open

1. The branch is not on main yet. Its whole fast suite was still running when this page was written; the tests of what it touches pass (two_tests 7, places 17, released 4, link 10, setup 7, adding 10).
2. The time a silent connection takes to come back in a mixed pair (the iroh session saw 24 to 26 s against 18.5 to 19.5 s): not measured here.
3. Automatic sync of a large vault with a released device; `VULTI-RESTORE-1` shown to one: not run.
4. Files that today's app adds beside a released store (`slots.lock`, `.<name>.lock`, `ssh-device`): the released version opens the vault with them there; whether its own Delete vault takes them away was not looked at.
