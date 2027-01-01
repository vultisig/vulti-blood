# The Windows app, handled roughly, on a real Windows

1 January 2027. On GitHub's own machines: Windows Server 2025 (x64) and Windows 11 (ARM). No machine of a person's, no TPM, no Windows Hello, no graphics card. Test vaults and made-up
words alone. Nothing here says the app is ready: that is the ledger's to say.

**The whole of `windows.yml` in one run, both processors, every step green: [run 53091129501](https://github.com/vultisig/vulti-blood/actions/runs/53091129501)**, build 4450 with the checks named here (commit 55e7796c4). The two apps beside each other
and the bad network, same commit, x64: [run 53091131137](https://github.com/vultisig/vulti-blood/actions/runs/53091131137), green. Where a run is not named below, it is the first of these.

**27.4.** The whole of it on 08f4a3229, both processors, every step green: [run 53197473574](https://github.com/vultisig/vulti-blood/actions/runs/53197473574). One small commit came after it (the names of key and backup files, and that a backup is read back once
written). On that last one, 94b68af13: the app's own tests (1,170 of 1,170 on both), the walks, the pictures, the window by hand, the looks: [run 53202809058](https://github.com/vultisig/vulti-blood/actions/runs/53202809058); the two apps beside each other, a vault's
move by backup and the bad network, x64: [run 53202962341](https://github.com/vultisig/vulti-blood/actions/runs/53202962341); the build on a bare machine: [run 53202798217](https://github.com/vultisig/vulti-blood/actions/runs/53202798217). All green. What follows is of 4450 where nothing else is said.

## An update over what people have

27.4, both processors, [run 53202883224](https://github.com/vultisig/vulti-blood/actions/runs/53202883224), steps `real` and `from`.

- **The real 26.46.4448**, made again from its own commit and with the sums that were noted of it then. By the EXE and by the MSI it goes on, and in its own window makes a vault, a picture key, a backup and a login. 27.4
  goes over it, opens that vault with that picture, and has the login with its name and password, and the switch in Settings as 4448 had left it; a login is added, and both are there after a new start. 30 of 30 each time.
- **From 0.0.1, 26.46.4448, 26.46.4463 and 27.3 straight to 27.4**, by the EXE (72 of 72) and the MSI (82 of 82): Windows' list says 27.4 alone, the vault's folder is as it was, and the MSI of the older number is
  refused afterwards. In these the older number stands on today's program.

Not tried: a vault of the release build, which wants Windows Hello; a PC of a person's.

## The app's own tests

`checks/windows/cases_app.sh`: the tests that `blood test` runs on Linux, made a program, since the test runner has no Windows. **1,056 ran: 1,049 went well on x64 and the same 1,049 on ARM.** The other 7 are for
another system, each with its reason in `cases_known.txt`, and the check is red should one of them go well. 65 more ask for what the test runner alone may have and are left out, by name in `cases_left.txt`.
What they play for the system (a folder, a clock, the keys) is played here too. Row by row, with what the app's own window did besides: `rows.tsv`, 167 of the ledger's 204 Windows rows have tests that all went well on
both; of the other 37 the table says what there is. Four have nothing: joining a Wi-Fi, the camera, an agent that settles saves, and `vulti-agent`.

## By hand, in the installed app's own window

`checks/windows/by_hand.ps1`, from the EXE and from the MSI: **96 of 96 each on x64, 87 of 87 each on ARM** ([run 53113245554](https://github.com/vultisig/vulti-blood/actions/runs/53113245554)), and the release build, which takes no test's words, 13 of 13 each. New in it: a second copy of the app ends and the first
comes to the front; a copied password carries the marks that keep it out of Windows' history and its cloud, and is gone after a minute; Ctrl+N, Ctrl+comma, Ctrl+F and Ctrl+L (x64 alone: the ARM machine passes no keys
from a program). Also: a made password, one word more, without numbers and special characters, and what it then says of the time to guess; a label; the list by label and by name, one kind alone and all;
Passwords or Files. Not pressed: "Your own" label, and the kinds besides Wi-Fi, 2FA and passwords. The menu bar was not looked at.

## Killed in the middle of a save

`checks/windows/killed.py` with `kill.c`. A login of three is changed and saved, and Windows ends the app (TerminateProcess) at one of the save's steps on the disk; the next start must open the vault,
show the two other logins as they were, and the changed one whole. **Once at each step: 192 of 192 on x64, 171 of 171 on ARM.** The steps (x64): 51 files made, 27 writes (ended after half of the bytes), 27 syncs, 27
renames, 60 times set; the number is not the same each time. The login was as before 54 times (x64) and 50 (ARM), as it was to be 138 and 121 times. 33 and 36 times the next start said that the last change
may not be saved. No half file is left once five seconds have passed. Control: the slots cut short after the kill, and the check is red, on both ([run 53072497812](https://github.com/vultisig/vulti-blood/actions/runs/53072497812), build 4446: 171 of 171 on both).

Not tried: a PC that loses its power. What the disk's own cache then loses is not seen by ending a program.

## Two devices on a bad network

`checks/windows/bad_net.py`, [run 53091131137](https://github.com/vultisig/vulti-blood/actions/runs/53091131137), x64: **12 good, 0 bad.** Two of this app with one vault, on one PC, by a relay on that PC and by
nothing else; the check stands between them and the relay. On each network one shows a code, the other scans it, both open, each saves a login, one changes a password, and each must have the other's.

| Network | Unlock and exchange, in all | Connections to the relay (reset by the check) |
|---|---|---|
| 300 ms there and back | 12 s | 8 |
| 1 Mbit/s, 100 ms | 12 s | 8 |
| 64 kbit/s, 200 ms | 28 s | 9 |
| 3 of 100 pieces stall up to 0.9 s | 14 s (21 s in another run) | 8 |
| every connection reset after 4 to 9 s | 11 s | 9 (7) |
| all connections silent for good, once, during the unlock | **131 s** | 14 |
| the relay away | neither opens; "Other device not found" on the one that scans | 4 |
| good, afterwards | 11 s | 7 |

In the end both hold all 29 logins, each with what was last saved. The silent one comes back by itself, but takes two minutes to notice. That part of the app is the same on every system.

Found while the check was made, and true of any system: a password changed on a slow network and locked four seconds later was not on the other device yet; it came with the next unlock.

**Again with 4463** ([run 53138582786](https://github.com/vultisig/vulti-blood/actions/runs/53138582786), x64): 12 good, 0 bad. The silent one takes **24 s** in all now, not 131; the rest 10 to 15 s, 64 kbit/s 36 s.

**The network card off for some seconds and on again, both apps open** (4463, [run 53158543921](https://github.com/vultisig/vulti-blood/actions/runs/53158543921), x64, step `gone`): both rest, under 2 % of a processor each, and what
each saves afterwards is at the other in 0.6 s; with tailcat alone and with iroh beside it. 14 good, 0 bad. The relay is on the same PC, so its way never broke: what is shown is that the app bears the card's going.

**Every UDP socket of both shut from outside** (the same run): both rest and the saves arrive in 0.5 s, by the relay. The app keeps the dead sockets: Windows calls nobody for them. Nothing is known in Windows that does this to
an app by itself. Under Wine, where the system calls a shut socket ready for ever, 4458 worked on and on (55 to 82 % of a processor) and 4463 rests and has new sockets.

Not tried: two PCs, another network under the app, a real sleep, ARM.

## The session ends, or the window is closed, right after Save

`checks/windows/quit.sh`, 13 of 13 on both. In the app's own window Save is pressed and in the same breath Windows' word comes that the session ends; when the app lets Windows go on, it is ended. Or the window is
closed in that breath. The login was there at the next start each time.

| | 1 login | 1,000 | 10,000 |
|---|---|---|---|
| the session ends: Windows waited (x64, ARM) | 0.2, 0.3 s | 0.4, 0.4 s | 1.1, 1.6 s |
| the window closed: the program was gone after | 0.3, 0.3 s | 0.5, 0.5 s | 2.1, 1.7 s |

With a disk that does not answer Windows waited 4.0 s (it gives five), and the vault opened afterwards, without that login. Each is one time in this run.

## Fuzzed

`checks/windows/fuzz.sh`, x64, the machine's own LLVM 20.1.8 with libFuzzer and AddressSanitizer, 120 s each: the C that only Windows has and that reads from outside.

| Reader | Inputs | Found |
|---|---|---|
| a picture, over Windows' decoders | 84,086 | nothing |
| a page of a PDF, over Windows' reader | 8,423 | nothing |
| the helpers' socket, frames in pieces | 1,188 | nothing |

Of earlier runs of the picture's and the PDF's, 96,306 and 17,311 ([53078948853](https://github.com/vultisig/vulti-blood/actions/runs/53078948853)), nothing either. That is little beside what Linux does.

Two copies with a guard taken out, the frame's longest length and the end of a stream, were both found. Windows' own decoders are not built for this, so no coverage comes from inside them. What
all systems share is fuzzed on Linux (`reports/fuzz/status.md`). libFuzzer does not exist for Windows on ARM.

## A release build from a bare machine

[Run 53078946748](https://github.com/vultisig/vulti-blood/actions/runs/53078946748): the lines of `release/README.md` ("Windows"), as they stand there, in a container with nothing but Ubuntu 24.04: both
packages for x64 and for ARM in 13 minutes, `release/check.py` 0 found, 0 faults. Two things were missing before and are mended: `get.sh` did not bring the commit that the notices' check reads, and no list
named `lld-18`, without which the compiler comes out with other bytes than the pinned ones. The packages are unsigned, and nobody installed these two.

## Pictures beside the Mac's

`checks/windows/looks.sh`, [run 53080473208](https://github.com/vultisig/vulti-blood/actions/runs/53080473208): the first page, the list, a login and Settings of the app's own window, 900 x 652 at 100 %, in
`pictures/` here; the list, a login and Settings of this app on a Mac are in `reports/handoff/mac/ui/parity-bundle-mac/` (28 December, so an older build, and with a longer Settings page). Places, sizes, words and colours
agree by eye. What differs:

- **Lines between the rows of the list were missing** at 100 %: of three, two. Mended in the shared list (`row-lines`), and pictured again: all there, on both processors. The pictures are of that build.
- **Sort and the button beside it had the same sign.** The released desktop app has two. Mended (70ea4a3b5) and seen with 4463 on both processors ([run 53149232471](https://github.com/vultisig/vulti-blood/actions/runs/53149232471), step `looks`).
- The signs are the released desktop app's, not the Mac's; the letters are Segoe UI's. As the released app.
- "Also used on 1 other logins": the program of the check has no table of words beside it. An installed app has; not looked at there.

Not looked at: dark, other scales, other languages, a graphics card, a person's eye.
