# Released versions and Blood: across, together, in place

2026-12-30. The owner's rule: "Nothing a released version stored may become unreadable." Linux, test vaults only; no Mac, phone or watch, nothing over the public relay. An experiment: no cryptographer has read the ports.
The runs marked * are of the branch, with main 6b5499ef and later in it. Released 26.6, 26.7, 26.8 and 26.9 ran as themselves: their Rust core and Kotlin engine, built from their tags, unchanged. "The app" is `blood/ui_app`, a process of its own. How to run it again: `checks/upgrade/README.md` on `vulti-wip/review-upgrade` (00925261a), where the mends below are too. **Before its merge (daacd1f75) the rows marked * were red on main.**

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

**One vault, a released device and the app**, each way of reaching (`reach.py`): local network, a kept Tailscale address, tailcat; the codes shown by the app 9 of 9 for each version (branch), by the released device 8 of 8 (app at b156039d).

**Large vaults** (`large.py`: Add device, then two unlocks, a login made on each side):

| Logins | A summary, bytes | Main at b156039d | Main at 38888b7a | * With the branch |
|---|---|---|---|---|
| 7,000 | 476,194 | | 7 of 7 | |
| 8,200 | 556,594 | 7 of 7 | 5 of 7 | 7 of 7 |
| 10,000, with 26.9 | 677,194 | 3 of 7 | 3 of 7 | 7 of 7 |
| 10,000, with 26.6 | | | | 7 of 7 |

Two released devices sync 10,000. They send a **sketch**, some 14 bits a record, where the app sent a summary that names every record; the app now does as they do. `message_piece` was no way out: a released device passes it over. Main at 8aa6c2dc sends pieces only to who reads them, which should mend the row of 8,200 by itself; that was read, not run. A held save (`vulti-wip/held-saves`) was not run beside a released device.

**Two vaults, both on a released device and both in the app** (`two.py`, app at 606068ccc; 26.6 has one vault a device): 63 of 63 checks with each of 26.7, 26.8 and 26.9. The app is added to both; unlocks of each by codes that either side shows, a login each way; then each side in the other one's vault: nothing crosses, and what was made meanwhile comes with that vault's next unlock. At the end every login of both vaults, on both sides, by name.
**A code of the vault that is not in front** was refused ("Not your vault"). On the branch the app does as the released one: it looks in both and brings the right one to the front. The name decides, then whose roster has the device. Run with the released device, both ways: 72 of 72 with each of the three. Where the name alone says it, the person is asked twice, once in each vault, for a change of vaults lets go of the first check; where only the other vault knows the device, once. The change as a Mac and an iPhone do it (a new window, a new core) was not run.

**A link that goes silent** (`silent.py`, app at 606068ccc; tailcat over a relay on this machine, no local network, times as shipped). Every connection is dropped without being closed, new ones go through; both sides save a login 4 s later. Seconds from the silence until both have both:

| First device, second device | Rounds | Seconds |
|---|---|---|
| 26.9, 26.9 | 4 | 106, 112, 161, 166 |
| app, app | 4 | 157, 161, 164, 167 |
| app, 26.9 | 4 | 107, 112, 115, 160 |
| 26.9, app | 2 | 166, 167 |
| 26.7, app | 1 | 110 |
| 26.6, app | 4 | 163, 166, 167, 170 |

No login was lost. A mixed pair is no slower than two of ours. The time is the road's: Tailscale's client and ours both give up a relay 120 s after the last word from it, and the devices dial once a minute, so it is one minute's try or the next. Which of the two changes from round to round, in mixed and unmixed pairs alike. The network gone altogether for 30 s: 32 to 35 s, once 106; for 90 s: 105 to 157 s. Over iroh alone the iroh session measured 18 to 26 s for a mixed pair.

**A share with another person, by scanning its code** (`share.py`, main b6ecfd9cb, which has the mend a7540ed6d; the owner's vault on two devices, tailcat over a relay on this machine): 22 of 22 checks with each of 26.6, 26.7, 26.8 and 26.9.
- Our vault, a released device scans: the owner is asked by name; the other person has the two logins that are shared and not the third; a login they save comes to the owner; a password that the owner changes goes to them; removed, they are told and have nothing left. 11 checks.
- A released vault, our app scans: the same, with 24 of 24 shared logins found by Get, each with its password. 11 checks.
The build before the mend fails the second way at its first step. Notes, cards and files of a share were not looked at in this run.
- A save of another person beside an own login waits for the owner; checked with a second device of 26.6 to 26.9 and with two and three own devices. On cf7b0a157 20 cases: 18 whole, two with one check wrong, both the script's (it pressed Discard on one device before it had looked at the other); mended, both whole, twice each, on 0f5d2a8c3.

**Many changes in a row over an open link** (`long.sh`, 4439 at 0f5d2a8c3, tailcat over a relay on this machine): 30 logins saved, 30 changed and 30 deleted on each side, 50 s of quiet, both locked and opened, 30 more saved on each. With 26.7 and with 26.9 10 of 10 checks each: every change on the other side, 0.09 s at most, and the link stood in the quiet. An app that sends none of its changes unasked, and one that also compares no logs, are both seen. 26.6 and 26.8: not run.

**Side by side on one device:** by reading alone (`reports/production/identifiers.md`). Not run.

## (a2) Our own builds, one over the other

The build on the owner's devices, 26.45 (4420, commit cafb426e), and a build of the branch over it (`installed.py`): 4420 makes a vault (69 entries), the newer build opens it in the same folder, 4420 again, the newer once more, a login added each time; the device's key file stays the same. One folder, as on the Pixel: 9 of 9 checks. Own folder and app group, as on a Mac and an iPhone, with two vaults: 24 of 24. Software keys, Linux. What went wrong on the iPhone was not the files: that build had another folder name and another key service (the release session's gate looks at names now).

**What it taught for the released app's update** (decision 74): a wrong name does not fail, it looks like a new device, and until now the app then made a new key. On the branch it does not: where a vault is that nothing opens (its key is gone; it lies under another name of ours; an update finds neither files nor keys, where the system can tell), no key is made, no vault is offered, and one page says so. "Start anew", behind a typed word, moves the old files whole into `before-<date>` first. Apple and Linux; Windows and Android wait for their sessions.

**A vault with the picture as its only key (decision 81)**, `vulti-wip/picture-alone` bcd60b09 with this branch in it: across with 26.6 and 26.9, 27 of 27 each (its backup is refused by a released restore, as decided; it moves back by Add device); over 4420 9 of 9. A released version that opens and saves such a vault drops the new field `alone` from its slot (`older.py`, four versions, each with and without the decoy's slot written, 56 of 56 checks): the app takes it back from the decoy's slot, and a backup made after that opens on a new device; where the released version had written the decoy's slot too, the app says it, saves no backup, and after "Make a new key" a backup opens again.

**The same vault beside each released version** (`codeless.py`; the branch on main d8705d51): 17 of 17 checks with each of 26.6, 26.7, 26.8 and 26.9. A released device added to it joins, two unlocks, a login each way each time; the backup from before goes into the open vault there, every login as before. Its backup on a released device alone is refused, as decided, and leaves nothing there. In the app the picture alone restores it. On the branch the backup page says: "Restore it with this version of Vulti or a later one. Older versions can't."

## (b) In place, and back (decision 74): kept, tested, built into nothing

A released version's own store, opened by the app where it lies, a login added, and opened by the released version again (`app.py`). Compared: 69 of 69 entries, 23 of 23 logins in the app; 87 to 89 values back in the released version.

| Store | States | Before | * With the branch |
|---|---|---|---|
| Apple's names, app folder and app group (laid out by us from the released engine's bytes; no Swift ran) | flat, without `roster.count`, `homes/0`, two vaults, `homes/1` alone, a late save, slots set aside, a second vault never opened, one half removed, one half made; and a move that was cut short, which must be refused with nothing written | a vault never opened, half removed or half made shut the whole device out | 148 of 148 checks, four versions |
| The released desktop app's own store (`DesktopStore.kt`, unchanged, wrote it): Windows and Linux | flat, a save made while locked, `homes/0`, two vaults, cut short | nothing opened | 43 of 43 |

What of it is sound: the bytes, the names, every state of the homes above, and the way back. What is not shown: Android's keystore, hardware keys, Swift's own files, the app lists of a real installation (`for-devices.md`). `core/released.blood` is called by no build.

**The move into the app group** left a whole older vault behind, which Delete vault did not reach. Mended: the originals go once the copy was opened, and with Delete vault; not before the note that everything was copied. Tested on Linux over the same folders (three cases); the copying itself is Objective-C and was not run. The quick key's old keychain item stays: removing a key is not this session's to decide.

**Two vaults on one device.** 4420 and the branch: above. Released with two homes: the one in front opens, the other is untouched, byte for byte. A second vault made by the app beside a flat one (`second-vault/`) is not seen by the released app, which moves the flat one into `homes/0`; the app finds both after that, and changes between them (`tests/places_tests.blood`).

## The core

100 vaults of each version (seeds 301 to 400), opened, compared, changed 60 times, given back, changed 20 times, opened again; core of main b156039d:

| | 26.6 | 26.7 | 26.8 | 26.9 |
|---|---|---|---|---|
| Compared | 119,012 | 119,106 | 118,607 | 118,782 |
| Wrong | 0 | 0 | 0 | 0 |

Stories over cut connections, 4 rows of 75: 79,667 compared, 0 wrong. Passkeys, backups, members, picture keys: 9,992, 0 wrong. 10,000 logins: 63,198, 0 wrong. Random schedules of two and three devices, a released version and Blood among them, 4,000: 3,984 ended as they must, 16 did not; what those are is with the coordinating session.

The core of main 6b5499ef: 50 vaults of each version, seeds 401 to 450: 236,926 compared, 0 wrong; stories 20,804, kinds 4,274, 10,000 logins 31,575, 0 wrong in each; schedules 1,000, 5 did not end as they must.

**Addresses.** After a setup or Add device shown by the app, the others had no relay address of each other until a first unlock on one network or by a scanned code. Mended on the branch: the released messages' own `tc` and `tcs`. Beside 26.6 to 26.9: the released device has the app's address right after the setup, where before it had none.

## A start that finds neither vault nor keys

On the branch the app itself marks that there was a vault: `had-vault`, an empty file beside the slots, from the first save on (for a vault of an earlier build: from its next start) until Delete vault or "Start anew". A start with the mark, no slots, no note of a deletion and no keys offers no new vault: one page says that what Vulti kept is not here. The mark says nothing of a decoy: it is there before any decoy's save, no later save writes it, and a slot says as much. It is no use where the whole folder went; then a person sees the first page.

`app.device.Disk.updated()`, which can say the same without a mark, as the sessions answered:

| System | How it could tell | Done | With the mark alone |
|---|---|---|---|
| Android | the package's times, and a trace of the app from before this start | yes, on `vulti-wip/android-production`, not on main; no real phone | |
| Windows | traces in the app's folder, which a start without a vault leaves too; no installer's record helps | no | the page, if the folder is there |
| Linux | the same traces; the package's record knows no account | no: it goes with the folder, as the mark does | the page, if the folder is there |
| iPhone | a file in the container, which outlives an update and goes with the app | no | the page, if the container is there |
| Mac | the same in Application Support, which outlives an app in the Trash | no | the page, if the folder is there |

A phone or a Mac filled from a backup has the slots and the mark, but not the keys: that is the page that says that the key is missing. By reading, not run.

## Can the checks fail?

27 mistakes put into the app, one at a time (`broken_app.py`): 27 of 27 seen by its tests. 11 put into the core (`broken.sh`), on 1 January on a fresh core of b92114d21: 10 of 11, the same as on 27 December (`at-9ad025cc.md`); not seen is `tie`, which of two versions of one second is taken first. And every row above marked * was red before its mend.

**The update in place on real devices:** `in-place-on-devices.md`.

## Open

1. **4436 (fb462cf0e), the whole set again, Linux:** `onlooker.py` 0 of 8,714 values, beside busy cores 0 of 5,312; `move.py` 27 of 27 with each of the four; `two.py` 72 of 72 with each of three; `codeless.py` 17 of 17 with each of the four; over 4420 9 of 9 and 24 of 24; released folders opened in place 180 of 180 and 49 of 49; `older.py` 56 of 56. `large.py`, 10,000 logins with 26.9, on cf7b0a157: 7 of 7. The earlier run on the move to Blood 0.0.27 is in this file's history. **Open there:** our page of a share can stay at "Sending"; its mend is with the walks session.
2. "On the branch" above: all of it is in main since 33d50745c (31 December); there the Mac's part and Android's are type-checked with the pinned compiler, and the Mac's compiled to IR; neither linked nor run.
3. Automatic sync of a large vault with a released device; `VULTI-RESTORE-1` shown to one: not run.
4. Files that today's app adds beside a released store (`slots.lock`, `.<name>.lock`, `ssh-device`): the released version opens the vault with them there; whether its own Delete vault takes them away was not looked at.
5. Side by side on one device, and everything that needs a Mac, a phone, a keychain or a keystore: not run.
