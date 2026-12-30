# Linux: towards production

30 December 2026. Branch `vulti-wip/review-linux` on main `a51bb258`, toolkit `vulti/review-linux-0.0.25` `dddb5f9b` (on `vulti/ui-one-0.0.25`), Blood 0.0.25. One container: Ubuntu 24.04, x86-64, 4 cores, no graphics card. Not ready: see "Owed".

## Beside the released app

`checks/linux/compare.py`: the released 26.9, built from source here at `3f6bfc16`, and our package, both unpacked. X11, a new home folder each start, drawn by software, medians of 5.

| | Released | Blood |
|---|---|---|
| From start until the first screen's button is painted, ms | 2,552 (2,310 to 2,864) | **780** (758 to 832) |
| Processor time in the first 8 s, ms | 5,280 | **1,200** |
| Processor time in 5 s at rest, ms | 20 | **0** |
| Memory (PSS), MB | 267 | **159** |
| Installed, MB | 159 | **23** |
| `.deb`, bytes | 80,153,048 | **7,737,308** |

Only the start and rest were compared. Unlock, Get, save, search and a large vault were not, nor a PC with a graphics card.

## Mended today

| What | Shown by |
|---|---|
| Without a graphics card the start screen used 3.2 of 4 cores without end | idle use 319 % before, 0 % after; on a PC with a card it still moves all the time |
| A 17th link was refused while 16 openers ran | the toolkit's test |
| One damaged frame ended an MJPEG camera | a test, red before |
| No browser was told of the helper, and the package had no extension | `checks/linux/browser.py`, 6 of 6: a real Chromium with the packaged extension is answered by the app |
| The packages lacked the notices of others' work | read in both packages. Needs `THIRD-PARTY-NOTICES.md` of `vulti-wip/review-store`: merge that first, or `build.sh` stops |
| The `.rpm` did nothing after it was removed | its script is in the package; **not run**, see below |

## Run on the packaged build

`vault.py` 27 of 27 on X11 and on Wayland, and its new scene `join` 3 of 3 on each. `doors.py` 11, `once.py` 10, `reminder.py` 14, all pass. The toolkit's `linux_shell_tests` 67 of 67, `host.py` 37 of 37 on each desktop with the address sanitizer (before the last toolkit commit), `a11y.py` 40 of 40. App 16,082,880 bytes, no AVX.
Of the Linux workspace's tests picked by name, 120 of 122 pass. The two others fail on main too: one expects the Mac's rows in Settings, the other is `Paste on the Scan page` (`desktop_tests.blood:71`), which is about Linux and Windows and has to be looked at.

## Owed

- **Install and remove in a clean system were not run for this build** (0.3.1): the sandbox refused the command, for the removals in it. The build of this morning passed 14 of 14 and 10 of 10. Four new checks in `package-deb.sh` and `package-rpm.sh` have therefore never run.
- TPM keys. The released app takes the TPM first; this one has the keyring alone.
- arm64: the released app ships both packages for it; here only x86-64 is built.
- Upgrade from a released version and back: nothing run on Linux.
- PDF pages, breach check, opening attachments.
- Firefox and Flatpak browsers: the files are written and tested as files, no such browser has run.
- Real polkit, logind, NetworkManager, portal, camera, graphics card, Fedora, a PC without AVX.
- The features row by row: 26 of 197 owed rows have a check of their own (`reports/linux/rows.tsv`), 13 of them whole.
