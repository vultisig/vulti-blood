# The Frameworks form with its arguments; the doors test; short texts after Lock; a new bundle

2026-12-28, 04:02 to 04:54 +04, the Mac session. Apple silicon, macOS 26.6. vulti-blood main `ffdeffed`, toolkit `e83a66ea` (the pin), the fork's Blood 0.0.23. Builds at `nice -n 19`, 4 jobs. Not committed.

## Outcome

- **(a) The mend holds: `window FOLDER` opened the test folder 10 of 10**, `VULTI_ARGS` alone 5 of 5, a walk 5 of 5. The keychain was never asked. Arguments that cannot be handed over start nothing, 20 of 20: exit 64. A normal start opens its own empty folder, 5 of 5.
- **Still true in a bundle, and no matter of the mend: `window FOLDER` makes the two helpers' sockets in the app's REAL folder**, 15 of 15. So never try `window FOLDER` with a bundle that has the owner's names.
- **(b) `d_doors_tests` is whole: 559 tests run, 0 failed.** Walks 489 well, 0 not, in the one-program form and in the Frameworks form.
- **(c) No copy of a short password or note was left after Lock, 0 of 120.** The program without the patch left none either, 0 of 120, so this does not show on a Mac that the patch mends the fault; it shows no harm.
- **(d) The owner's bundle is made, signed and not started.**

## Safety

**By which names the program finds its things** (read in `main.c`, `one.blood`, `core/own_name.blood`, `on_mac/real_app.blood`, `watched.blood`, `keys_mac.blood`, `host_mac.blood`):

| What | From |
|---|---|
| Its folder, with the sockets | `own_name.NAME`, in HOME/Library/Application Support |
| The group's folder and keychain group | Info.plist's `VultiAppGroup` and `VultiSharedKeychainGroup`, taken only if they end in `own_name.SHARED` |
| Keychain items | the services `own_name.ID` and `own_name.SHARED` |
| Where accounts share | `own_name.ACCOUNTS`, in /Users/Shared |
| Whether it starts | the bundle's identifier must be `own_name.ID` |

`main.c` lays the arguments in `VULTI_ARGS`, over whatever stood there; the library reads only that. No argument at all means the real app. The launcher itself names nothing.

**The copy** was "Frame Probe 107", `test.frameprobe107`, with folder, group, services, /Users/Shared folder, browser host and Bonjour types of its own, and no network (`rename.diff`; `bundle.sh` had to be changed in the copy to allow such names). In every file of the built bundle: `Vulti Blood` 0, `org.vulti` 0, `com.vulti` 0, `blood.screens` 0 (`names.txt`).

Besides, every start ran in a sandbox of macOS that refuses all files of the owner's app folder, its group folder and settings (`deny.sb`; tried: refused). All but the normal starts were refused the keychain too. The one program with the owner's names that ran is the fast tests' own, in the same sandbox.

**The owner's app folder, names and dates only: 22 names, the same names and times before the first start (04:05) and after the last (04:54).** Newest change 2026-12-27 21:10:10. The owner's running copy was still running.

## (a) The Frameworks form

| Start | Tries | What opened |
|---|---:|---|
| `window FOLDER`, no `VULTI_ARGS` | 5 | the test folder, 5 |
| `window FOLDER`, another test folder in `VULTI_ARGS` | 5 | the folder of the argument, 5; the other untouched |
| no argument, `VULTI_ARGS` alone | 5 | the test folder, 5 |
| `walk FOLDER SCRIPT` | 5 | the test folder, 5; 9 steps well each; its own folder unchanged |
| no argument at all | 5 | its own empty folder, 5: "Add vault", no "Unlock" (`normal-home.png`) |

How it is known: a small library in the program wrote down each file it opened, made, renamed or removed and each question to the keychain (`opens.m`); the times of the files in both folders; and the vault opened with the test folder's keys and showed its made-up login. In all 15 `window` starts: the keychain never asked, no file of the group opened. macOS made the group's empty folder, because the program asks where it is. In the first of them my script looked before the window was up, so only the login and the file log speak for that one.

**In its own folder each `window` start made `agent.sock` and `browser.sock` with their locks, and removed those that were there.** `watched.blood` opens the helpers' doors in the app's real folder also over a test folder, in any bundle. No vault file or key was read there.

**What it cannot hand over**, 5 tries each:

| | Exit | Words |
|---|---:|---|
| an empty argument, last or first | 64 | `vulti: an argument that is empty or has a tab in it` |
| a tab in the folder's name | 64 | the same |
| `setenv` made to fail | 64 | the same words, which are then not the reason |
| one word, `window` (it can be handed over) | 2 | the usage line |

It ended in 14 to 20 ms, left nothing running and changed nothing in its own folder.

The windows were tried in a copy signed without the hardened runtime, which my library needs. The walks and the refused arguments, `setenv` apart, ran in the hardened copy as `bundle.sh` makes it.

## (b) Tests and walks

| | Now | Last time |
|---|---|---|
| Fast tests | 559 run, 0 failed | 559 or 560 run, 1 failed |
| Walks, one program | 489 well, 0 not | 489, 0 |
| Walks, Frameworks form | 489 well, 0 not | not run |

The walks ran in renamed copies.

## (c) Short texts after Lock

The check that the repository names, `ui_secure/app/steps.py`, is for Linux alone (`/proc`, `LD_PRELOAD`); none is named for a Mac. So copies of a made-up password and a made-up note, 18 bytes each, were counted in the program's memory 2 s after Lock. Before each Lock: unlock, open the login, reveal the password, then in turn go back, edit and cancel, or edit and save.

| | Locks | Copies after Lock | Copies of the password while it is shown | Of the note |
|---|---:|---:|---:|---:|
| Main, with the patch, Frameworks form | 120 (12 programs, 10 each) | **0** | 5 | 13 to 19 |
| The same without commit `ae5d0355`, one program | 120 (12, 10 each) | **0** | 7 to 8 | 13 to 19 |

The commit speaks of one run in forty on Linux, by a walk with more steps than mine. That fault did not appear here in either program. Fewer copies while the vault is open goes the patch's way, but the two programs also differ in form.

While the note was on the window my script read nothing from it and clicked at fixed points: its own reading leaves copies (one trial run showed 1 copy of the note for that reason). Not counted: blocks as they are freed, and texts on the stack while the vault is open, which `steps.py` does on Linux.

## (d) The owner's bundle

| | |
|---|---|
| Path | `SCRATCH/e107/owner/Vulti Blood Screens.app` |
| From | main `ffdeffed`, toolkit `e83a66ea`, no patch; no `--links`, `--exports`, `--library` or `--plugin` |
| Signature | `org.vulti.blood.screens`, team 243DQ8379V, hardened runtime, whole; the same signing rule as the bundles before |
| Size | 16,778,063 bytes in 8 files (last: 16,728,719) |
| Program, `vulti-mcp`, `vulti-native-host` | 16,156,016, 203,728, 187,008 |
| Names of the released app, in the three programs and Info.plist | 0 |
| `_vulti._tcp` | 0 |

Info.plist is the same file as last time. Not started; Launch Services does not know it (`bundle.txt`).

## What stays, and what was not run

- Left: SCRATCH/e107 (the bundle, clones, programs, test folders); Launch Services knows the renamed copy in it. Deleted: the copy's settings, its folders in Application Support, Group Containers and /Users/Shared, and its three keychain items.
- macOS asked nothing that the scripts saw. The general clipboard was not touched. My windows stayed behind the others.
- In the fast tests, 5 lines say "not looked at: no /proc here": those searches of memory do not look on a Mac, and pass.
- Not run: `window FOLDER` with the owner's names, on purpose; the slow tests; an unlock with real keys; `--plugin` and the Safari socket; the network.

`system-mac-13/`: outputs, scripts, the changes to the copy, two pictures.
