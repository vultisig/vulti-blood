# Lock over a stuck save again; the full disk's words; a new bundle; toolkit `e83a66ea` (queue entry 101, a to d)

2026-12-28, 02:42 to 03:40 +04, the Mac session. Apple silicon, macOS 26.6. vulti-blood main `351817e8`, toolkit `e7ba34a6` (the pin) for (a) to (c) and `e83a66ea` for (d), the fork's Blood 0.0.23. Builds at `nice -n 19`, 4 jobs. Checked in renamed scratch copies ("Vulti Blood Stuck", "Vulti Blood Pull") with made-up vaults. Not committed.
Main moved to `641042da` meanwhile; nothing in `blood/ui_app`, `blood/ui_shell` or `mac/ui-shell` changed.

## Outcome

- **(a) The edit survives Lock over a stuck save: 16 of 16**, and idle lock: 4 of 4. Last night 4 were lost.
- **(a) If the disk never answers, the vault stays open in memory behind the locked home** for as long as the program runs, and nothing on the screen says so. After a stop the vault is whole and the edit is lost, also without a word: 4 of 4.
- **(b) The locked home says "Error / Could not save the vault / OK"**: 6 of 6.
- **(c) The owner's bundle is made, signed and not started.** It has no `Contents/Frameworks` and no Safari socket: those come only with options that were not asked for. In a scratch copy both work.
- **(d) `e83a66ea` is GOOD for the pin**: 0 of 120 pulls and 0 of 200 clicks lost with a program taking the keys, the same with nothing taking them; page solid; badge no longer cut; 74 of 74 checks; smoke tests 9 of 9.

## (a) Lock over a stuck save

The test folder was on a disk image of 24 MB. My library in the program held one rename of the save. The edit is Retire; Lock was pressed about 0.4 s after it.

| Held 9 s at | Tries | Locked after | The edit, once the disk answered |
|---|---:|---|---|
| `activity.bin` | 4 | 2.2 to 3.1 s | there, 4 of 4 |
| `roster.json` | 4 | 2.1 to 3.0 s | there, 4 of 4 |
| `main.log` | 4 | 2.1 to 3.1 s | there, 4 of 4 |
| the slot | 4 | 2.2 to 3.0 s | there, 4 of 4 |

**While it waits** the app shows the list as always, with the retired login still in it. No word says that something is being saved or that Lock was pressed (`waiting.png`). The locked home then says nothing either, before or after the disk answers. Each vault was read by a second program afterwards: 19 entries, no error.

**Idle lock**, a rename held for 60 s, the program's own idle clock moved on by 901 s: it locked while the save was still held, at the next 30 s look. The edit was there after the disk answered, 4 of 4: Retire at `activity.bin` and `roster.json`, a changed user name with its form open at the slot and `main.log`.

**A disk that never answers**, one try at each of the four files. What is in memory was measured by counting a made-up password of the vault in the program's own memory:

| | Copies found |
|---|---:|
| Vault open | 3 |
| Locked, nothing held, after 2 s | 0 |
| Locked over a stuck save, after 2, 30 and 90 s (4 runs) | 3 each time |
| The same, once the disk has answered (1 run, held 20 s) | 0 |

- So the vault is still open behind the locked home until the disk answers or the program ends; there is no limit of time. This is what `App.lock` says it does ("only then is the vault ended").
- **Unlock in the same program** takes the picture key and then stays on that page without a word. It goes on to the vault's name the moment the disk answers, and the edit is there (2 of 2, held 60 s).
- **After a stop** (SIGTERM, ended at once) and a new start: the vault opens, 19 entries, no error; **the edit is lost and nobody is told**, 4 of 4.
- The save's half-made file (`.activity.bin.blood-tmp-…`, 364,261 bytes) stays in the vault's folder, also after the next unlock and the next save (1 run). None of three made-up names and passwords could be read in it.

Only one rename was held. On a real disk that hangs, other calls would hang too, some perhaps on the thread that draws.
**Left to the owner: Lock as the Mac sleeps.** The Mac was not put to sleep.

## (b) Disk full: edit, Save, OK, Cancel, Lock

| | Runs | Locked after | The locked home says | The edit |
|---|---:|---|---|---|
| Disk still full at Lock | 6 (4 HFS+, 2 APFS) | 0.03 to 0.04 s | **"Error", "Could not save the vault", "OK"** | lost |
| Room again before Lock | 1 | 0.03 s | nothing | there |

At Save the app says "Error / not written". The message on the locked home stays until OK (`disk-full-home.png`), then the home is as usual, and it does not come back at the next Lock. No file changed while the disk was full. In 2 of the 6 my script did not press OK, so for those two only the words were read; the lost edit is from the other 4, and one time of locking was not measured.

## (c) The owner's bundle

| | |
|---|---|
| Path | `SCRATCH/e103/owner/Vulti Blood Screens.app` |
| From | main `351817e8`, toolkit `e7ba34a6`, no patch, no `--links`, no `--exports` |
| Signature | `org.vulti.blood.screens`, team 243DQ8379V, hardened runtime, whole; the same certificate as before |
| Size | 16,728,719 bytes in 8 files |
| Names of the released app, in the three programs and Info.plist | 0 |
| `_vulti._tcp` | 0 |

| File in `Contents` | Bytes | Last night |
|---|---:|---:|
| `MacOS/vulti-blood` | 16,106,672 | 15,958,624 |
| `MacOS/vulti-mcp` | 203,728 | 355,216 |
| `MacOS/vulti-native-host` | 187,008 | 338,352 |
| `Resources/words.pack` | 217,540 | the same file |
| `Resources/words/en.json` | 7,504 | 7,504 |
| `Info.plist` | 2,837 | the same file |
| `PkgInfo` | 8 | 8 |
| `_CodeSignature/CodeResources` | 3,422 | 3,422 |

**No file is new beside last night's.** Made with the same options (`--words` and the two helpers). Not started; Launch Services does not know it.

What entry 101 calls new, tried in the scratch copy:

- **`words.pack`** was in last night's bundle already. German and Japanese read from it: the locked home and the first screen of the list, no English text left that the pack has a word for (`lang.txt`).
- **`Contents/Frameworks`** comes only with `bundle.sh --library`. It holds one file, `libvulti_blood.dylib` (18,322,816 bytes): the whole app and AutoFill's rules; the program beside it is then 52,272 bytes. macOS loads it with the hardened signature as `bundle.sh` makes it, and the app unlocks, saves and locks from it. It names nothing of the released app. This form is of use only with AutoFill's extension, which needs profiles from Apple (`reports/ext/mac.md`).
- **In that form the program does not see its arguments on a Mac**: `plain FILE` started the app itself. It stopped by itself, since another copy of mine ran, before it touched a key or a file. A person's start has no arguments, so it does no harm there, but **`window FOLDER` would open the real folder and keys instead of the test ones**. For my test I let it read them from `VULTI_ARGS`, as `one/build.sh` does for Linux (`one-args.diff`, one line).
- **The Safari socket** is `safari.sock` in the app group's folder of the copy's own name (`HOME/Library/Group Containers/243DQ8379V.org.vulti.blood.stuck.shared`), mode 600. It is made only if the bundle holds `PlugIns/VultiSafari.appex`; **the owner's bundle has none, so it makes none**, which was seen in a scratch copy made the same way. With a stand-in program in the extension's place it answered "locked": true, and false after unlocking. The same program under another identifier and path got no answer. In the owner's bundle the group is its own, `…org.vulti.blood.screens.shared`.
- `VultiSafari.appex` itself compiles and signs (355,245 bytes, its 3 tests pass). It was not put in a bundle that ran, and not tried in Safari.

## (d) Toolkit `e83a66ea`

**`sysprobe check`: 74 ok, 0 failed, twice**, which is what `system.md` expects. `mac_smoke_tests` 9 of 9; the four Objective-C files compile without a warning.

| `e83a66ea` | kept, no resign | kept, resign | lost |
|---|--:|--:|--:|
| Pulls, my helper takes the keys | 89 | 31 | **0 of 120** |
| Clicks, my helper takes the keys | 186 | 14 | **0 of 200** |
| Pulls, nothing takes them | 120 | 0 | **0 of 120** |
| Clicks, nothing takes them | 200 | 0 | **0 of 200** |

"Resign": the window lost the keys between press and release. The same kit as `system-mac-10`; no input during any round.

**The swiped page is solid**: 4 films (2 let go past half, 2 thrown), 160 stills, none with a mixed colour or a strip.

**The badge on the way back is whole: cut by 0 points** (it was 2 to 4 for 0.07 s). 2 films of `pages`. It now stops at 34 to 35 points from the left; the edge that cut it is at 21. For the first 5 or 6 pictures, some 0.05 s, the leaving page still shades it, as before. Near the end it touches a tile of the list, where my program cannot measure it; there I looked at an enlargement (`badge-way-back.jpg`).

**GOOD for the pin.** The app itself was built with it and is what the pulls and clicks ran in. Late frames were not measured.

## What stays, and what was not run

- Left: SCRATCH/e103 (the bundle, clones, programs, films) and the toolkit's working tree DEV/Vulti/blood-fork-wt/ui-all-e83a. Both disk images are detached and deleted. My copies' settings, support folders and group folders are deleted; no keychain item under their names.
- macOS asked nothing that the scripts saw. The general clipboard was not touched. The owner's running copy was still running at the end.
- For the rounds with the helper and for the films my windows came to the front, each time after more than 2 minutes without input. During the films the Mac's input clock began again: my own scroll events, or a person; I cannot tell which.
- For about 8 minutes one of my copies ran without its script, because I had deleted the script by mistake: a made-up vault, locked, its window perhaps in front. It was stopped and the round begun again.
- Not run: Lock as the Mac sleeps; a real 15 minutes; a disk that hangs in every call; AutoFill; Safari itself; the languages other than German and Japanese; late frames.

`system-mac-12/`: the runs' outputs, the pictures, the scripts and the changes to the scratch copies.
