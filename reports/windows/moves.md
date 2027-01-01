# Windows: a vault on the released version and on the Blood app; pictures that leave nothing

31 December 2026. Real Windows on GitHub's machines, test vaults alone, all made and taken away there. What was not run is said at the end of each part.

## A vault moves across, and is on both (decision 73)

`checks/windows/moves.py`, in the job `beside` of `.github/workflows/windows.yml` (by hand: `only: beside`). Windows Server 2025, x64,
[run 53053162053](https://github.com/vultisig/vulti-blood/actions/runs/53053162053), commit 1ecb6f904: **26 good, 0 bad.** The released side is v26.9 (`fd40ba83`): its own Kotlin engine, with its
Rust core and its library of tailcat built from their source on that machine, driven by `checks/upgrade`'s driver. The Blood side is the test build `vulti.exe`, by its scripts.

| | |
|---|---|
| Backup of a released vault with 69 entries, restored on the Blood app with its code and picture | 23 of the 23 logins that a script's line can say are as 26.9 shows them; again after a new start |
| The Blood app's own backup, given to 26.9 | refused, as expected: the vault has a picture key alone (decision 81) and 26.9 wants two keys. 26.9's own vault is as it was |
| The Blood app added to the released vault | the 23 logins; over two unlocks what each side saved arrived at the other |
| A released device added to the Blood app's vault | the same; 80 of 80 values of the first vault, files too, are on it as they were |
| The released MSI and ours, side by side (`checks/windows/beside.sh`) | ours goes on and off, as EXE and as MSI, and nothing of the released app's changes |

The two spoke by a relay on that machine (`checks/net/tailcat-peer`). Windows' firewall kept the three programs from every other machine; a control, a copy of curl under the same rule, got nothing
out while curl itself did. On Linux with the Windows app under Wine, in a network of loopback alone: 26 good, 0 bad, too. A broken copy (one password expected otherwise) is seen.

Not run: the released app's window (its engine was driven); versions before 26.9; ARM, for which there is no released app; two PCs; a public relay.

## Pictures and cards leave nothing in memory

- Every picture of the app goes through pkg/image's functions that wipe (`blood/ui_secure/pictures/callers.sh`: 11 calls, none unmarked; red before, in nine places). On Linux `pictures.sh` finds
  9,315,361 bytes in freed blocks without the mark and 0 with it. One of its 114 lines is red here: 58 bytes on the stack after the first small PNG. They are addresses, a length, and a number that is
  another in each run over the same picture: not the picture's.
- Windows' reader of cards (`vp_words`): the copy of the page that Windows read, and the strings of its lines and words, are wiped. `checks/windows/read.c` looks through the program's memory
  afterwards: a control that wipes nothing leaves the page's row of points once and a word of it twice; ours neither. x64 and arm64,
  [run 53039163490](https://github.com/vultisig/vulti-blood/actions/runs/53039163490).

Not looked at: what other processes of Windows' keep, and WIC's and the PDF reader's own memory.
