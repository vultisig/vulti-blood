# Linux: towards production

30 December 2026. Branch `vulti-wip/linux-2`, on main `6b5499ef`: Blood 0.0.27 (`vulti/all-0.0.27` `f26e8fb64`), toolkit `vulti/linux-0.0.27` `9ff78b25c` (on `vulti/ui-0.0.27` `63b83b6fe`). One container: Ubuntu 24.04, x86-64, 4 cores, no graphics card. Not ready: see "Owed".

## Blood 0.0.27 against 0.0.25

Same machine, `checks/linux/compare.py`, medians of 5. The new build also has the identity in the keyring, no core dumps and very large pictures.

| | 0.0.25 | 0.0.27 |
|---|---|---|
| Start until the button is painted, ms | 740 | 753 and 760; one run gave 843, and the build before it varied as much (742, 868) |
| Processor time in the first 8 s, ms | 1,150 | 1,090 to 1,200 |
| At rest, 5 s | 0 | 0 |
| Memory (PSS), MB | 159.0 | 153 in the later runs, 159.5 in the first |
| App, bytes | 16,082,880 | 16,145,136; 17,321,696 with iroh, which main has since |
| `.deb`, bytes | 7,737,308 | 7,526,096 (7,923,904 with iroh), with xz's filter for x86 code, which alone saves about 476,000 |

What broke: a layer that needs a raw `extern service` has to be handed it from `main` (the opener); `origin.patch` and some names, mended by the Android session's branch, which is merged here. Nothing else.

Run on the packaged build: `vault.py` 29 of 29 on X11 and on Wayland, `doors.py` 11, `once.py` 10, `reminder.py` 14, `browser.py` 6, `identity.py` 6, `dumps.py --quiet` on the app and both helpers. The toolkit's `linux_shell_tests` 83 of 85; the two others (Compose sequences; a probe that clang 18 does not build) fail on `vulti/ui-0.0.27` without these commits too.
**The workspace's whole suite** (`blood test app --skip-tag slow --timeout=120`): 856 of 856, with main merged in; two tests that fill or hang a disk need more than the 30 seconds that a test has by itself on this machine. The first run ever, 828 of 851, had 23 red: all of them tests that play a Mac (Quick Look, the SSH agent, "this Mac", a PDF's preview, a row's menu while another is open) or that ran out of time. None was a fault of the app. Before those, a passkey code held to the camera was one: it was not told for what it is on Linux and Windows.

**At rest**, locked, in 10 seconds: 131 wakings on Wayland and 192 on X11 (by the kernel's count of switches), 0 ms of processor time in 5 s. 100 of them are the network's thread, which looks around every 100 ms (`road.blood`, shared), 20 the two that listen to the desktop, 4 iroh's; the window's own thread has 5 on Wayland and 66 on X11, not looked into.

- **The network's identity** is an item of the keyring (the secrets review's design). One that lay in a file goes in, and the file goes once the keyring gives it back. No keyring, a refusal, or one that nobody unlocks: the file stays. Seen with a stand-in, and with GNOME's own keyring for the first case. A new one: `checks/linux/identity_new.py`, 5 of 5, with a relay in a network that has nothing but itself: made when the first code is shown, in the keyring and in no file, the same at the next start, another where it was taken away.
- **A missing header of the desktop** stops the build and is named: tried without Wayland's, wgpu's, D-Bus's, RandR's and HarfBuzz's. Before, the same build said "ok" and gave a program without a window.

## arm64

Built on this x86-64 machine (`linux/pkg/arm64.sh`): `.deb` 7,665,712 bytes, `.rpm` 7,680,673; the same files and the same dependencies as the x86-64 packages. The renderer's library is wgpu-native's own v29.0.1.1 for aarch64 (SHA-256 `015fcdf1…`, `release/pins`), the desktop's libraries are Ubuntu's from ports.ubuntu.com, whose lists apt checks by signature.

Run under qemu's user mode, without a window: `blood/ui_app/walk.sh` 489 lines of 489, as on x86-64; a vault made on arm64 opens on x86-64 and the other way round (57 lines of 57 each); `vulti-mcp` starts and answers. **Not run on hardware: the window, the graphics, the keyring, the packages' installation, and every speed.**

## Keys in a TPM

Written, and OFF until its cryptography has been read: `reports/linux/tpm.md`.

## Beside the released app on one computer (decision 73)

No file of the two packages has the same path. Folder, keyring attribute (`vulti-blood`, not `vulti`), polkit action, timer, icon and window class are the app's own.

**`otpauth:` links.** Both offer to open them, and where the person never chose, the desktop takes the first by file name. `vulti-blood.desktop` came before `vulti.desktop`, so installing this app took the links from the released one. The desktop's name for it (file, icon, window class) is therefore `vultiblood`, proposed for the owner to confirm; package, program and folders stay `vulti-blood`. `checks/linux/side.py`, 8 of 8, and red with the name of before. The released app offers no file types.

## arm64

Built on this x86-64 machine (`linux/pkg/arm64.sh`): `.deb` 7,665,712 bytes, `.rpm` 7,680,673; the same files and the same dependencies as the x86-64 packages. The renderer's library is wgpu-native's own v29.0.1.1 for aarch64 (SHA-256 `015fcdf1…`, `release/pins`), the desktop's libraries are Ubuntu's from ports.ubuntu.com, whose lists apt checks by signature.

Run under qemu's user mode, without a window: `blood/ui_app/walk.sh` 489 lines of 489, as on x86-64; a vault made on arm64 opens on x86-64 and the other way round (57 lines of 57 each); `vulti-mcp` starts and answers. **Not run on hardware: the window, the graphics, the keyring, the packages' installation, and every speed.**

## Keys in a TPM

Written, and OFF until its cryptography has been read: `reports/linux/tpm.md`.

## Beside the released app on one computer (decision 73)

No file of the two packages has the same path. Folder, keyring attribute (`vulti-blood`, not `vulti`), polkit action, timer, icon and window class are the app's own.

**For the owner: `otpauth:` links.** Both offer to open them, and where the person never chose, the desktop takes the first by file name: `vulti-blood.desktop` comes before `vulti.desktop`, so installing this app takes the links from the released one. A name that sorts after it (`vulti_blood`, `vultiblood`) leaves them there; `org.vulti.blood` does not. Tried with `update-desktop-database`, `gio` and `xdg-mime`.

## Start and rest, beside the released app

With Blood 0.0.25. `checks/linux/compare.py`: the released 26.9, built from source here at `3f6bfc16`, and our package, both unpacked. X11, a new home folder each start, drawn by software, medians of 5.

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

## Run on the packaged build of 0.0.25

`vault.py` 27 of 27 on X11 and on Wayland, and its new scene `join` 3 of 3 on each. `doors.py` 11, `once.py` 10, `reminder.py` 14, all pass. The toolkit's `linux_shell_tests` 67 of 67, `host.py` 37 of 37 on each desktop with the address sanitizer (before the last toolkit commit), `a11y.py` 40 of 40. App 16,082,880 bytes, no AVX.
Of the Linux workspace's tests picked by name, 120 of 122 pass. The two others fail on main too: one expects the Mac's rows in Settings, the other is `Paste on the Scan page` (`desktop_tests.blood:71`), which is about Linux and Windows and has to be looked at.

## Owed

- **Install and remove in a clean system were not run for this build** (0.3.1), nor for 0.3.2 and 0.3.3: the sandbox refused the command, for the removals in it. The build of this morning passed 14 of 14 and 10 of 10. Four new checks in `package-deb.sh` and `package-rpm.sh` have therefore never run.
- TPM keys: written, off, not read by a cryptographer, no real TPM asked.
- arm64 on a real machine.
- Upgrade from a released version and back: nothing run on Linux.
- PDF pages, breach check, opening attachments.
- Firefox and Flatpak browsers: the files are written and tested as files, no such browser has run.
- Real polkit, logind, NetworkManager, portal, camera, graphics card, Fedora, a PC without AVX.
- The features row by row: 26 of 197 owed rows have a check of their own (`reports/linux/rows.tsv`), 13 of them whole.
