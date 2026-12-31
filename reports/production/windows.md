# Windows: what runs, on what, and what is missing

2026-12-31, Windows session. "Real" is GitHub's `windows-2025` (x64) and `windows-11-arm`: no TPM, no Windows Hello, no graphics card, nobody at the
keyboard. Test vaults alone; an app that a check starts as a person does is kept by the firewall from every address but the machine's own. Nothing is signed.

## On Blood 0.0.27: branch `windows-to-27`, 3733c8613, for main

The final pins: compiler `565f42c7` (`f77f9ca7…`), libLLVM 20.1, toolkit `7877893d`. The two rows by the window are run 52879955313, on that commit. The others are run
52868726755, on `b5cd8ee67`: between the two lie one line of the script that prepares the tests, and the window test itself. Main at `2c0d0c6f5`, on 0.0.23, was green on
x64; on arm64 the toolkit's own test ran out of its time there (52855923143), as in every run before with that older toolkit. On this one it passes.

| Real Windows | x64 | arm64 |
|---|--:|--:|
| The core's cases against the Rust: 3,560,991 each | 0 wrong | 0 wrong |
| **An installed test build by its window alone**, from the EXE and from the MSI: a new vault with its picture alone, no way on before two copies of the picture are saved, one of them read back, the backup, a login, lock, unlock, "On trial" (iroh) switched off in Settings, a new start: the login is there and the switch still off | 55 of 55, twice | 55 of 55, twice |
| An installed release build the same way, up to the page that asks for Windows Hello; it makes no vault without | 11, twice | 11, twice |
| A login filled by the app itself, Chrome and Edge | 8 | 8 |
| MSI; EXE | 48; 44 | 48; 44 |
| App scripts | 520 | 520 |
| Helpers' door; accounts of one PC; pictures and PDF; a page of the web; browsers | 27; 23; 19; 16; 14 | the same |
| Keys; the port of them, two apps side by side in it | 27; 42 | 27; 42 |
| A disk that never answers | 19 | 19 |
| The toolkit's own test | 19 groups | 18 groups |
| Whom the network trusts (`windows-relays`): Windows' root store decides; another name, an old one, a stranger's, one in Disallowed are refused. Run 52825848935, branch `windows-relays-try`, an earlier compiler and toolkit; that code is on main now | 8 | 8 |
| Two throw-away devices of ours on one machine, by iroh's public relay euc1-1, one run a processor (decision 85), run 52882859096, the same branch: an address there, one dials the other, 100 KB each way at once, the end is told | 0.9 s, 0.38 s, 2.32 s, right | 0.8 s, 0.35 s, 2.25 s, right |

"By its window": `checks/windows/by_hand.ps1`, through what a screen reader is told, and keys. The full way is a test build's, with stand-in keys. **No release build
has held a vault on Windows yet**: that wants a PC with Hello and a person (`reports/windows/on-a-pc.md`).

Chrome's filled login on arm64 was red now and then: the extension fills and then signs in, the test's page went on, and a slow machine read it too late. The page
stays now: green on both in every run since.

## Beside the released 26.9

Its installers built from its public source in the workflow, both apps on one account, network blocked, no graphics card, medians of 5 (least to most), x64.
Run 52843577854, on `be541d788`: the same compiler and toolkit, before the setup with a picture alone.

| | Released 26.9 | Blood, release build |
|---|--:|--:|
| Installer, EXE; MSI, MB | 88.2; 87.5 | **7.1; 9.9** |
| Installed, MB | 142.7 | **18.4** |
| From start until its window is there, ms | 2,276 (2,207 to 2,499) | **113** (99 to 184) |
| Processor time in the first 8 s, ms | 4,922 | **1,219** |
| Private memory; private working set, MB | 291; 152 | **184; 86** |
| Processor time in 5 s, from 8 s after the start, ms | 0 (0 to 31) | 0 (0 to 16) |
| Threads woken in 5 s, from 8 s after the start, before a vault | 119 (3 to 142) | 112 (109 to 112) |

- The two times are not of one kind. The released app's is when its first button is seen. Ours lets no program picture its window, so it is when Windows lets the
  window go, which the toolkit holds back until its first frame; what that frame shows was not seen.
- Neither app changes a file, an entry of the registry or a shortcut of the other, by EXE or by MSI: 15 checks.
- **At rest**, the release build before a vault, 5 s counted from 25 s after the start, five starts, the middle one: 44 wakings on x64, 43 on arm64; processor time 0 to 16 ms
  (52885219283). The network's thread has 10 and 5 of them; about 32 are Blood's own thread pool, which reads no process clock on Windows. The fork session's mend for the
  next pin, not in this one, takes those to 1: 14 and 13 in all (52885221918). In three of the twenty starts a thread ended within the 5 s and its count went from the sum, which
  then says too little; the counts by thread are the same in all.
- The table's last two rows are counted from 8 s after the start, for both apps: ours still looks for a relay every 50 ms then, for its first ten seconds, and no longer after.
- The page of the very first start moves its drawings for ten seconds. With no graphics card and Windows' animations on (the arm64 machine) that takes about two processors
  for as long as it moves, 26 s of processor time in the first 8 s, and about 7.4 s at every later start. On a PC with a graphics card: not measured.
- Not compared: unlock, search, saving, a large vault, a PC with a graphics card, arm64 (26.9 has no arm64).

The core beside the Rust, 89 calls, its time as a part of the Rust's, the middle one (52868726755): arm64 (Cobalt 200) 0.48, 86 faster; x64 (EPYC 7763) as we ship it, for
any PC, 0.56 and 81; built for PCs with AVX2, 0.47 and 84. Slower on x64: `newLogin` 1.73 (a microsecond), the list by date 1.38, "mail" typed 1.30 (each under 0.1 ms),
hiding a key in a picture 1.16, reading it out 1.10, and three by a twentieth or less. On arm64: `newLogin` 1.60, reading a log of 1,000 logins 1.43, hiding a key 1.05.

## Release build

- `release/build.sh windows-x64` and `windows-arm64` on 0.0.27: EXE and MSI, `release/check.py` finds 0 of 53 marks. The same bytes here and on GitHub's machine, all
  four files (EXE and MSI, x64 and arm64), of `3733c8613`. The commit's time is in them, so another commit gives others.
- It stops where its C compiler, linker, archiver or the two libraries that do their work are not the pinned bytes, or others are loaded: six damaged sets, each refused.
- It hears no switch of the runtime's or the toolkit's; the test build beside it does.
- **MSI** (`windows/pkg/msi.py`, by `wixl`): for one account, no administrator; the EXE and it refuse beside each other. Windows refused the first ones (2211): rows that
  were put in afterwards lay out of the table's order. Wine takes such a one, and loses an updated product; `msi.sh` means something on a real Windows alone.
- **The relay's identity** is sealed by DPAPI for the account; a release build has no way to an open file.
- **The two keys in Windows' store** are named by the app's id. Two apps on one account neither see nor remove each other's: 6 checks on each processor. The released
  app's names are others. A test vault made on Windows before 30 December opens no more.

## Known differences and limits

- **A PDF is read by Windows' own reader (Windows.Data.Pdf) inside the app's process.** Linux gives it to a process that can do nothing else. A fault in Windows' reader
  would be a fault in the app here. Not begun: a process of its own for it.
- Files' times: the app gives those of its folder one time of access and of change after each unlock, and NTFS keeps them so, also with a reader that has one open and after
  the disk was taken away and brought back (a probe with the same calls, x64 and arm64, 52893692378). The time of creation it leaves as it is.

## Missing

- A person at a PC: TPM, Hello, a release build with a vault, camera, Wi-Fi, Narrator, SmartScreen, a graphics card, more than one screen.
- The app itself by a public relay: the two devices above are the network's test program, on one machine and with made-up keys; no app of ours has synced that way on
  Windows, nor two machines behind two routers.
- The released store taken over in place (decision 74): not begun here. Signing: the owner's.
