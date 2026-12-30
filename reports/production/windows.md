# Windows: what runs, on what, and what is missing

2026-12-30, Windows session. "Real" is GitHub's `windows-2025` (x64) and `windows-11-arm`: no TPM, no Windows Hello, no graphics card, nobody at the
keyboard. Test vaults alone; an app that a check starts as a person does is kept by the firewall from every address but the machine's own. Nothing is signed.

## On Blood 0.0.27: branch `windows-0.0.27`

Compiler `0dda65b3` (`eb60a19b…`), libLLVM 20.1, toolkit `2579547b` or `d8f45f35`. Main builds Windows with 0.0.23 until all move.

| Real Windows | x64 | arm64 | Run |
|---|--:|--:|---|
| The core's cases against the Rust: 3,560,991 each | 0 wrong | 0 wrong | 52798050623 |
| **An installed test build by its window alone**, from the EXE and from the MSI: a new vault, both keys saved and read back, a login, lock, unlock, "On trial" (iroh) switched off in Settings, a new start: the login is there and the switch still off | 58 of 58, twice | 58 of 58, twice | 52839567128 |
| An installed release build the same way, up to the page that asks for Windows Hello; it makes no vault without | 11, twice | 11, twice | same |
| A login filled by the app itself, Chrome and Edge | 8 | 8 | same |
| MSI; EXE | 48; 44 | 48; 44 | 52798050623 |
| App scripts | 489 | 489 | same |
| Helpers' door; accounts of one PC; pictures and PDF; a page of the web; browsers | 27; 23; 19; 16; 14 | the same | same |
| Keys; the port of them, two apps side by side in it | 27; 42 | 27; 42 | 52820590920 |
| A disk that never answers; no dump of a struck app or helper | 19; none | 19; none | 52798050623 |
| The toolkit's own test | 19 groups | 18 groups | same |
| Whom the network trusts (`windows-relays`): Windows' root store decides; another name, an old one, a stranger's, one in Disallowed are refused | 8 | 8 | 52825848935, branch `windows-relays-try` |

"By its window": `checks/windows/by_hand.ps1`, through what a screen reader is told, and keys. The full way is a test build's, with stand-in keys. **No release build
has held a vault on Windows yet**: that wants a PC with Hello and a person (`reports/windows/on-a-pc.md`).

Chrome's filled login on arm64 was red now and then: the extension fills and then signs in, the test's page went on, and a slow machine read it too late. The page
stays now: green on both in 52839463873 and 52839567128.

## Beside the released 26.9

Its installers built from its public source in the workflow, both apps on one account, network blocked, no graphics card, medians of 5 (least to most), x64.

| | Released 26.9 | Blood, release build |
|---|--:|--:|
| Installer, EXE; MSI, MB | 88.2; 87.5 | **7.0; 9.9** |
| Installed, MB | 142.7 | **18.4** |
| From start until its window is there, ms | 2,815 (2,714 to 3,005) | **114** (111 to 141) |
| Processor time in the first 8 s, ms | 5,719 | **1,328** |
| Private memory; private working set, MB | 294; 152 | **184; 86** |
| Processor time in 5 s at rest, ms | 16 | 16 |
| Threads woken in 5 s at rest, before a vault | 118 (80 to 124) | 108 (106 to 110) |

- The two times are not of one kind. The released app's is when its first button is seen. Ours lets no program picture its window, so it is when Windows lets the
  window go, which the toolkit holds back until its first frame; what that frame shows was not seen.
- Neither app changes a file, an entry of the registry or a shortcut of the other, by EXE or by MSI: 15 checks.
- Wakings: "road" 10 in 5 s while no relay is in reach; about 30 are Blood's own thread pool, which reads no process clock on Windows (the fork session has it).
- Not compared: unlock, search, saving, a large vault, a PC with a graphics card, arm64 (26.9 has no arm64).

The core beside the Rust, 89 calls: arm64 0.47 of its time in the middle, 84 faster, as with 0.0.23. x64: 0.58 and 81, where 0.0.23 had 0.48 and 86; the machine was
another one, as the Rust's own times say, so this shows neither a loss nor none.

## Release build

- `release/build.sh windows-x64` and `windows-arm64` on 0.0.27: EXE and MSI, `release/check.py` finds 0 of 42 marks. The same bytes twice (x64). `d8f45f35` gives the
  bytes of `2579547b`; compiler `565f42c7` those of `0dda65b3` for app, helpers and core, on both processors.
- It hears no switch of the runtime's or the toolkit's; the test build beside it does.
- **MSI** (`windows/pkg/msi.py`, by `wixl`): for one account, no administrator; the EXE and it refuse beside each other. Windows refused the first ones (2211): rows that
  were put in afterwards lay out of the table's order. Wine takes such a one, and loses an updated product; `msi.sh` means something on a real Windows alone.
- **The relay's identity** is sealed by DPAPI for the account; a release build has no way to an open file.
- **The two keys in Windows' store** are named by the app's id. Two apps on one account neither see nor remove each other's: 6 checks on each processor. The released
  app's names are others. A test vault made on Windows before 30 December opens no more.

## Missing

- A person at a PC: TPM, Hello, a release build with a vault, camera, Wi-Fi, Narrator, SmartScreen, a graphics card, more than one screen.
- The way to a public relay from Windows, never tried. Until `windows-relays` lands, the app on Windows trusts no relay's certificate, and so would reach other
  devices on the local network alone: read in the code by the iroh session, not run.
- The released store taken over in place (decision 74): not begun here. Signing: the owner's.
