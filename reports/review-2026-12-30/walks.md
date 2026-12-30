# Review 2026-12-30: "walks", the app as a person meets it

Looked at: vulti-blood `c513f7a1` against `4ff681a` (28 December, the last commit of the walks). Linux x86-64, blood 0.0.23, the toolkit that `workspace.sh` pins for it. Nothing here was run on a Mac, a phone, Windows or in a browser.
Mends and tests: branch `vulti-wip/disk-mend`, four commits on main of 08:30 UTC, for session A to land; the review's first state is `vulti-wip/review-walks`. Nothing of the code was changed on main by me.

## Findings, the worst first

1. **No vault can be made or saved on Android and in the web demo.** `cd545c3b` (30 December 09:48 +04) gave `service Disk` two functions, `checked_read` and `checked_remove`, with bodies that mean "failed" (`blood/ui_app/core/device.blood:10`). Every save goes
   through the first (`newer_in_slot`, `core/stored.blood:336`). A layer that was not given them compiles and refuses everything: `Lent` (`android/ui_shell/phone.blood:246`) and `Disks` (`web-demo/blood/web/account.blood:34`).
   Run: both layers' own lines on Linux, less what another app lends through Java and the demo's shared folder, make a vault and save a login: "refused: not written" on both, "saved" on the app's `Folder`. The AutoFill extension's `Files` (`mac/ui-shell/extensions/fill/fill_ext.blood:48`) lacks them too; it seems to write no slot (read, not run).
   Since `61852d39` (07:43 UTC) the three have them. On the branch: no default bodies, so that the next one does not compile; `blood/ui_app/disks.py`, which finds such a layer in code that Linux never builds (8 of 17 at `c513f7a1`, 4 of 17 now, all of tests, 0 on the branch); and Android's own test, from the Android session, which I have not run.
2. **Get gives an old password after an unlock.** An open device leaves a sealed package for a locked one, for its next Get (`main/device.bin`, `core/brought.blood`). If that one is unlocked before it does a Get, its store is made anew, but the package stays; the next Get, or the browser, puts the old one over it. So a password that was
   changed since is given as it was, 40 seconds later, after Lock, and after another save. The released app drops the package at an unlock (`dropDevicePackage`, AppModel.swift:1894). Not of these two days: the build of 28 December has it. Found by the two-hour run, seed 1002899, shrunk to 13 steps.
   Mend and test on the branch (`auto_tests`, "a package that waits for Get goes with an unlock"): red on main, green with it.
3. **Delete vault on a full disk leaves the vault, without its key.** Same commit, `Stored.remove_held` (`core/stored.blood:597`): the key's slot goes first, then a filler has to be written, and where that is refused the rest is not done. What a person has then: "not written"; the vault is
   still offered and cannot be opened by this device, nor deleted, which needs it open; Get's store with its passwords is still there. Before, and in the released app (`delete`, Storage.swift:612, read), the main vault goes first and a filler is not waited for.
   `delete_full_tests` on the branch: red on main, green on the code of 28 December, green with the mend.
4. **Eight tests of the app are red on main**, of 664 without the slow ones. Seven of them were green on 28 December, run again today; the eighth is new.
   "every screen fits the smallest window, part 1", "Get runs beside the window", "None found: Add", "beside a vault of its own", "only shared logins here": 'Clear' lies over 'Site, App or File' by 44 by 44, a button inside the field that the layout's gate calls an overlap.
   "a lost key is said over every screen": the version's line ends at 757 in a window of 700, though its limit was loosened by 23 points in the same days (`tests/own_keys_tests.blood:75`). "keys in the list" (`tests/list_keys_tests.blood:66`). New: "Fitted menu rows" (`tests/menu_caption_tests.blood:25`).
   `push.sh` pushes nothing with a red test, so what made these red did not go through it, or went with another toolkit. Not known: whether they are green with the 0.0.25 compiler, for which `workspace.sh` takes another one.
5. **The walks had not built on main since 28 December 19:20** (`6da77aa4`, a new sheet, `TakePhoto`; then `AskLabel`, and finding 1 in the walks' own disk). So nobody walked the app through the changes of these two days, and nothing said so: no gate builds them. On the branch `push.sh` does, and lets four short walks go (`checks/walks/gate.sh`): red without the new sheet's name, tried.
6. **21 texts of the new screens are in English in all ten other languages**, one of them a warning: "Pairing replaces the original vault's emergency key." Also "Restore backup", "Switch vault", "Use recovery keys", "Another vault". Counted by a search of the diff, so there may be more. "Restore missing items or open a separate vault"
   has taken the place of a translated text, which also said that a backup is encrypted and what opens it.
7. **Reminders are off until a person turns them on**, on a Mac. The released app asks once by itself after the first save that waits (`UnsyncedReminder.askOnce`, AppModel.swift:1227). The test that held this was changed to expect the new way (`tests/inbox_screens_tests.blood:209`, `fcccac0e`). For the owner: meant?
8. **A pairing that the released app does not have**: a code `VULTI-RESTORE-1:` and the messages `restore_request` and `restore_vault` (`core/adding.blood:580`, `flow.blood:276`). It stands in no protocol text here. The new device says which vault it wants, by the public key, and learns that vault's name; the approval stays with the old devices.
   Nothing wrong was found by reading; I have not walked it (below), and it is a protocol, which wants a reader who knows them.
9. **A page costs 10 to 17% more processor time to draw.** One fixed list of steps on both builds, the least of 5 runs, beside other work: opening a login and going back 150 times 1.30 to 1.44 s, in a vault of one login 0.73 to 0.85, Settings 1.33 to 1.54, 40 logins added 1.36 to 1.53, scrolling 0.76 to 0.78, eight times Lock and open 2.24 to 2.21.
10. **A new test takes four and a half minutes in a debug build** beside other work ("backup first: recover records and an attachment", `tests/restore_tests.blood:309`) and has 30 seconds, without the tag `slow`. It is green when it is given the time. "a save that hangs at any of its files" ran out of its time too on this busy machine, and is green alone.

## What was asked

| | |
|---|---|
| Main as it is, two hours on 3 cores | 3,900 walks, 787,219 steps in 1 h 55 min, 339 states, 1,644 ways between them; 485 to 490 walks of each kind, two people and faults among them. Nine alarms, each run again: one fault of the app (2), eight mistakes of the model |
| The broken copies | 36: 30 of the 32 of before (`04` is replaced by one of ours, `20` shows in the memory alone and was not run), and 6 for sharing and the helpers. In one pass, up to 100 seconds each beside other work: 34 noticed, the whole app quiet over 56 walks. The other two, "a bot is given all it asked for" and `09-photos-stay`, were noticed when walked longer: after 52 walks in 78 seconds, and 204 in 284. Two patches, `01` and `06`, had to be fitted to moved lines; they break the same |
| Fault 5, a file lost when Lock comes | mended: seed 700144 is well, and its tests are green in the suite of main |
| Two people who share | 970 walks of the run; no fault of the app |
| The helpers at the door | in the 2,930 others; the browser showed fault 2, nothing was told that the person refused |
| What was done to `checks/walks` and the model | nothing: no commit of the other agent touches it. No rule loosened, no step removed |
| `checks/ui-driver` | new, one commit. Its self-test runs and refuses what it should (LLD 18 here; it asks for 19). `build.sh` was not run. No gate calls either |

The eight, mended in the model: an agent was blamed for the person's own edit over a dead disk (four, and the two of 28 December); a note emptied by its format buttons and then locked, which goes by design; a login whose "site" is a text that is no host (two, and the one left open on 28 December): Get never finds it, and the original's core
refuses such a host too (`normalize_host`, read); and a login saved on a locked device that another device had saved too, changed, and deleted by hand later: the deletion stands.

## Tests that were changed

`git diff` over `blood/ui_app/tests`: no file has fewer tests than before. Of the assertions that changed, those that no longer hold what they held: the reminder (7) and the version's line (4). The others follow moved layouts and new names. The broken copies of the app's own list (`broken.sh`, `items_broken.txt`) were fitted to new lines; I read those changes and did not run the lists.

## Size and re-use

The walker, which holds the whole app without a window: text 12.84 MB on 28 December, 12.38 MB now. That is not the size of a release.
Patches carried in place of a shared change: 13 files under the `ui_shell` folders and `blood/ui_app`, of which `field-tabs.patch` and `origin.patch` go into the toolkit at every build of a workspace.

## Not checked

- The new ways in: import of a backup, pairing by it, a second vault, Join, Take Photo, Paste. The walks press their buttons where they stand on the way, but have no backup to give, and no rule of the model knows them.
- Android, iOS, Windows, the web demo and the Mac as programs; the 0.0.25 compiler; the slow tests; `push.sh`, `slow.sh`, `steps.py`, the memory after Lock (`memory.py`) and the long sitting, which were not run again.
- Cryptography: the diff of my area was read for it and changes none; the ports under `blood/` were not read.
