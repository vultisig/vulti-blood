# The Windows app, handled roughly, on a real Windows

1 January 2027. Build 4446 with the checks named here, on GitHub's own machines: Windows Server 2025 (x64) and Windows 11 (ARM). No machine of a person's, no TPM, no Windows Hello,
no graphics card. Test vaults and made-up words alone. Nothing here says the app is ready: that is the ledger's to say.

## Killed in the middle of a save

`checks/windows/killed.py` with `kill.c`, [run 53072497812](https://github.com/vultisig/vulti-blood/actions/runs/53072497812). A login of three is changed and saved, and Windows ends the app
(TerminateProcess) at one of the save's steps on the disk; the next start must open the vault, show the two other logins as they were, and the changed one whole. **Once at each step: 171 of 171 on
x64, 171 of 171 on ARM.** The steps: 48 files made, 24 writes (ended after half of the bytes), 24 syncs, 24 renames, 51 times set. The login was as before 47 times (x64) and 50 times (ARM), as it
was to be 124 and 121 times. No half file is left once five seconds have passed. Control: the slots cut short after the kill, and the check is red, on both.

Not tried: a PC that loses its power. What the disk's own cache then loses is not seen by ending a program.

## Two devices on a bad network

`checks/windows/bad_net.py`, [run 53072500098](https://github.com/vultisig/vulti-blood/actions/runs/53072500098), x64: **12 good, 0 bad.** Two of this app with one vault, on one PC, by a relay on that PC and by
nothing else; the check stands between them and the relay. On each network one shows a code, the other scans it, both open, each saves a login, one changes a password, and each must have the other's.

| Network | Unlock and exchange, in all | Connections to the relay (reset by the check) |
|---|---|---|
| 300 ms there and back | 12 s | 8 |
| 1 Mbit/s, 100 ms | 12 s | 8 |
| 64 kbit/s, 200 ms | 28 s | 9 |
| 3 of 100 pieces stall up to 0.9 s | 21 s | 8 |
| every connection reset after 4 to 9 s | 11 s | 9 (6) |
| all connections silent for good, once, during the unlock | **131 s** | 14 |
| the relay away | neither opens; "Other device not found" on the one that scans | 4 |
| good, afterwards | 10 s | 9 |

In the end both hold all 29 logins, each with what was last saved. The silent one comes back by itself, but takes two minutes to notice. That part of the app is the same on every system.

Found while the check was made, and true of any system: a password changed on a slow network and locked four seconds later was not on the other device yet; it came with the next unlock.
Not tried: two PCs, a network that changes under the app, a real sleep, ARM.

## The session ends right after Save

`checks/windows/quit.sh`, runs [53072660335](https://github.com/vultisig/vulti-blood/actions/runs/53072660335) (4446) and [53072713940](https://github.com/vultisig/vulti-blood/actions/runs/53072713940) (with `quit-saves`, which is on main since).
In the app's own window Save is pressed and in the same breath Windows' word comes that the session ends; when the app lets Windows go on, it is ended. The login was there at the next start each
time: 1, 1,000 and 10,000 logins, x64 and ARM, both builds. Windows waited 0.2 to 1.5 s. With a disk that does not answer it waited 1.5 s before and 4.0 s now (Windows gives five), and the vault opened
afterwards, without that login. Each is one run.

## Fuzzed

`checks/windows/fuzz.sh`, [run 53078948853](https://github.com/vultisig/vulti-blood/actions/runs/53078948853), x64, the machine's own LLVM 20.1.8 with libFuzzer and AddressSanitizer, 240 s each: the C that only Windows has and that reads from outside.

| Reader | Inputs | Found |
|---|---|---|
| a picture, over Windows' decoders | 96,306 | nothing |
| a page of a PDF, over Windows' reader | 17,311 | nothing |
| the helpers' socket, frames in pieces | 719 (its waits were too long; mended since) | nothing |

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
- **Sort and the button beside it have the same sign.** The released desktop app has two. Told to the Linux session, whose list of signs Windows uses. Open.
- The signs are the released desktop app's, not the Mac's; the letters are Segoe UI's. As the released app.
- "Also used on 1 other logins": the program of the check has no table of words beside it. An installed app has; not looked at there.

Not looked at: dark, other scales, other languages, a graphics card, a person's eye.
