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
**One difference:** a code of the vault that is not in front. The released app looks in both and brings the right one to the front; ours says "Not your vault", and the person has to change vaults first. Nothing is lost. Not mended.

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

**Side by side on one device:** by reading alone (`reports/production/identifiers.md`). Not run.

## (a2) Our own builds, one over the other

The build on the owner's devices, 26.45 (4420, commit cafb426e), and a build of the branch over it (`installed.py`): 4420 makes a vault (69 entries), the newer build opens it in the same folder, 4420 again, the newer once more, a login added each time; the device's key file stays the same. One folder, as on the Pixel: 9 of 9 checks. Own folder and app group, as on a Mac and an iPhone, with two vaults: 24 of 24. Software keys, Linux. What went wrong on the iPhone was not the files: that build had another folder name and another key service (the release session's gate looks at names now).

**What it taught for the released app's update** (decision 74): a wrong name does not fail, it looks like a new device, and until now the app then made a new key. On the branch it does not: where a vault is that nothing opens (its key is gone; it lies under another name of ours; an update finds neither files nor keys, where the system can tell), no key is made, no vault is offered, and one page says so. "Start anew", behind a typed word, moves the old files whole into `before-<date>` first. Apple and Linux; Windows and Android wait for their sessions.

**A vault with the picture as its only key (decision 81)**, `vulti-wip/picture-alone` bcd60b09 with this branch in it: across with 26.6 and 26.9, 27 of 27 each (its backup is refused by a released restore, as decided; it moves back by Add device); over 4420 9 of 9. A released version that opens and saves such a vault drops the new field `alone` from its slot (`older.py`, four versions, each with and without the decoy's slot written, 56 of 56 checks): the app takes it back from the decoy's slot, and a backup made after that opens on a new device; where the released version had written the decoy's slot too, the app says it, saves no backup, and after "Make a new key" a backup opens again.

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

## An update that finds no vault

`app.device.Disk.updated()`: this start follows an update, not a first install. With no vault, no slots and the keys gone, the app then says that the vault is gone; where it is false, a person sees the first page, which offers a new vault.

| System | How it could tell | Done |
|---|---|---|
| Android | the package's times of install and update, and a trace of the app from before this start | yes, 92ed6abe2 on `vulti-wip/android-production`, not on main; a real phone not run |
| Windows | only by traces of the app in its folder; no installer keeps a record. They are there too after a start without a vault, and after an uninstall. A mark written when the first vault is saved would tell | no: the first page |
| Linux, Mac, iPhone | asked, not answered yet | no: the first page |

Windows' and Android's rows are as their sessions say.

## Can the checks fail?

27 mistakes put into the app, one at a time (`broken_app.py`): 27 of 27 seen by its tests. 11 put into the core on 27 December (`broken.sh`): 10 of 11 (`at-9ad025cc.md`). And every row above marked * was red before its mend.

## Open

1. The branch is on main up to f6c53d1f (merge daacd1f75); "with the branch" above is main from there on. Its whole fast suite at f6c53d1f: 808 of 808. The slow part, main at 1a70d7dc8: 14 tests, 0 failed, and every check on the release program went well.
2. A code of the vault that is not in front (above). An updated app that finds no vault says so only where the system can tell (above).
3. Automatic sync of a large vault with a released device; `VULTI-RESTORE-1` shown to one: not run.
4. Files that today's app adds beside a released store (`slots.lock`, `.<name>.lock`, `ssh-device`): the released version opens the vault with them there; whether its own Delete vault takes them away was not looked at.
5. A released device beside a held save, side by side on one device, and everything that needs a Mac, a phone, a keychain or a keystore: not run.
