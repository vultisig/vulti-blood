# What needs a real Windows machine

Wine is not Windows. Each entry says what to run and what must be seen.

## Seen on a real Windows

**The newest run, 52204769884 of 2026-12-28, x64 and arm64, and what failed in it: the top of `plan.md`.** Below is an older one.

By `.github/workflows/windows.yml` (decision 68), on GitHub's `windows-2025`, x64, no TPM, no person. Run 52166626770, 2026-12-27, commit `56199204`: **every step passed.**

| Entry | What | Result |
|---|---|---|
| 1 | The core's cases, answered by the released app's crates built on that machine | **3,558,650 cases, 706,235 with a damaged argument: 0 traps, 0 wrong**; 24 groups, two seeds; deepest stack 197 KiB. The number is not `core.md`'s, since the Rust draws once less from the random source there and so makes other cases |
| 2 | The app's scripts | **489 lines went well, 0 did not** |
| 3 | The toolkit's own test | **13 groups of 13**, with the two that Wine cannot do |
| 4 | The window | it draws: 10,111 colours on the screen. **The picture was not looked at by me**: this session's network refuses the host where GitHub keeps it (`first-page`, seven days) |
| 7 | Dumps | Windows told to keep a dump of every program that fails: the control left one for each of three faults, **the app's answer left none**. In that run only `CrashDumps` was looked at, for a variable was misnamed; run 52189459499 looks at the error reports' folders too, and passes |
| 8, in part | The calls of the key store, software provider | 27 checks of 27: made, found by another process, deleted; 200 of 200 shared values, 200 of 200 signatures; not given out as numbers or PKCS 8; DPAPI. Shared values come little end first |
| 9 | The installer, silent | **26 of 26** |
| 8, in part | **The port of the keys** (`keys_win.blood`), software provider | **27 checks of 27**: made, the same identity in another process, deleted; 50 of 50 shared values against Blood's own arithmetic, all refused before the person is asked; 50 of 50 signatures; a vault with no keys is told so and nothing is made; a damaged file is not taken for a missing one. The person is a stand-in: **Windows Hello says that it cannot ask there** |
| 5, in part | The core's speed beside the Rust | `speed.md`: faster in 83 rows of 89, slower in 5 |

A check that was green and proved nothing: in the run before, the control of the dumps left none either. Git Bash hands down to its programs that faults are passed over.


## Checks pending for the patched 0.0.25 build

- Run the toolkit smoke on Windows x64 and ARM64 with the `65f5328b` pin.
  Its keyboard test sends repeated Shift+2, UTF-16 pairs and UTF-32 text.
  Check that text arrives once per count, Alt+numpad release inserts once
  and the Unicode support probe inserts nothing. Also hold a printable key
  in Search and check that a held shortcut still acts only once.
- In Narrator, move by heading in Help and Settings. Headings without
  a rank should appear at level 1. Check with Accessibility Insights
  that ordinary labels still have no heading rank and that a reused
  node no longer advertises a heading once it becomes a label.
- In Files, open two synthetic multi-page PDFs with visibly numbered pages.
  Check first, middle and last pages. Switch between documents during loading,
  then reopen each one and check its own page. After an unavailable page,
  the visible page should remain usable and the next request should work.

The Linux checks used the extracted Windows input and UI Automation
handlers, synthetic PDF replies and unsigned SDK smoke links for both
architectures. Narrator, native keyboard, IME and Windows PDF rendering
still need a Windows run.

## How it could be run: the owner decides

| | What it needs | What it can show | What it cannot |
|---|---|---|---|
| **A PC of the owner's**, Windows 11, x64 | someone at the keyboard for Hello, half an hour for the first round; no compiler: the program is built here | all of the list | |
| **A Windows runner of GitHub Actions** in this repository (`windows-2025`, also `windows-11-arm`) | a workflow file, written after decision 68; free for a public repository; the logs and pictures are public, so test vaults alone | entries 1 to 4, 6, 7 and 9; drawing by Microsoft's software renderer (WARP); real CNG, DPAPI, clipboard, registry | Windows Hello, a TPM chip, a camera, Wi-Fi, a real graphics card, a person's desktop |

Proposed: the runner for each change, the PC for the milestones.

## The list

Files: `vulti.exe` and `test.exe`, built here by `windows/ui_shell/workspace.sh` and `checks/windows/core.sh`; the cases from `mac/differential`. PowerShell, in the folder with them.

1. **The core's cases, on real Windows.** For each `cases.<part>.<seed>`:
   `cmd /c "test.exe < cases.key.1" | Select-Object -Last 2`. Must be: the counts of `core.md`, 0 traps, 0 wrong, and the stack below 512 KiB.
2. **The app's scripts with no window.** `.\vulti.exe walk w1 create.txt`, then the other scripts in the order of `blood/ui_app/walk.sh`. Must be: every line "ok", no "blood trap".
3. **The toolkit's own smoke test.** `.\smoke.exe`. Must be: "overall -> ok". Under Wine two groups fail for want of Windows' fonts and window manager.
4. **The window.** `.\vulti.exe window w2`. Pictures of the first page, a vault made, the list, a login, Settings; light and dark; at 100, 150 and 200 percent; moved between two screens of different scale.
5. **Speed beside the released app** (decision 40): the same vault, start to first page, open, search, scroll with 10,000 logins, frames late; memory at rest; both installers' and folders' size. Medians of 5.
6. **Copying a secret.** Copy a password, press Win+V: it must not be in the history. After 60 s Ctrl+V gives nothing. Copy, then copy a word in Notepad: after 60 s the word is still there. Copy, then quit: nothing is left.
7. **Dumps** (decision 63). After a forced fault there must be no file of ours in `%LOCALAPPDATA%\CrashDumps` or in the reports of `C:\ProgramData\Microsoft\Windows\WER`.
8. **Windows Hello and the TPM**, once written: a prompt in front of the window; refused, nothing opens; a PC with no PIN says what to do; `certutil -csp "Microsoft Platform Crypto Provider" -key -user` names the experiment's two keys, and neither can be exported.
9. **The installer.** `setup.exe`, then again, then a newer one, then Uninstall in Settings, Apps: the folder `%LOCALAPPDATA%\Vulti Blood Screens` stays. With the app open it must ask to close it and change nothing. What SmartScreen says to an unsigned one.
10. **Locking**, a vault open each time: Win+L, sleep and wake, another account, sign out. The vault must be locked when the person is back, and before the computer sleeps.
11. **Narrator** says the name and role of every control on the first page (decision 57: no more than that).
12. **Input methods**: a note in Japanese and one in Chinese by Microsoft's own; none is offered in a secret field.
13. **Drops.** From Explorer: a file, several, a folder, one with a non-Latin name and one with a path of more than 260 letters, onto the open list, the files, the locked first page and Scan. Each comes in or says why not, and the originals stay where they were. From a program that runs as administrator nothing comes: Windows refuses it.
14. **The reminder.** Lock, save a login, set the file in `main\inbox` two days back, start again after 10:00: one toast that stays in the notification centre, our icon in the tray; a click on either brings the window. It does not come twice that day, and the icon goes when the save has joined the vault.
