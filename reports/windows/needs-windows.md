# What needs a real Windows machine

Nothing below has been run. Wine is not Windows. Each entry says what to run and what must be seen; the results go under it with the machine's Windows version.

## How it could be run: the owner decides

| | What it needs | What it can show | What it cannot |
|---|---|---|---|
| **A PC of the owner's**, Windows 11, x64 | someone at the keyboard for Hello, half an hour for the first round; no compiler: the program is built here | all of the list | |
| **A Windows runner of GitHub Actions** in this repository (`windows-2025`, also `windows-11-arm`) | a workflow file, which I write only with your yes; free for a public repository; the logs and pictures are public, so test vaults alone | entries 1 to 4, 6, 7 and 9; drawing by Microsoft's software renderer (WARP); real CNG, DPAPI, clipboard, registry | Windows Hello, a TPM chip, a camera, Wi-Fi, a real graphics card, a person's desktop |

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
