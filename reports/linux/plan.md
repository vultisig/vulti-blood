# Vulti for Linux in Blood: the plan

2026-12-27. Decision 60: the released Linux desktop app is the bar for features and speed. Decision 61: the look is the Blood Mac app's, not the released Linux app's. An EXPERIMENT for test vaults: nothing ships, no cryptographer has read the ports.

**State, 2026-12-28: the app runs from its package; most rows are still owed.** In a clean Ubuntu 24.04 the `.deb` installs, and the installed app makes a one-device vault, opens it, keeps a login and copies it, driven by hand-like clicks and keys in a software-drawn window. Of the 197 owed rows 24 have been looked at in the running app: 13 work, 11 in part (`rows.tsv`, each with its test and what stood in for a real desktop). The other rows are the shared screens' and have not been tried here.

| Check, all in `checks/linux/` | Result |
|---|---|
| `vault.py`: a vault made and used by hand | 26 of 26 on each of X11 and Wayland, five of them over a disk that never answers; 6 of 6 of one scene from the installed package of 27 December |
| `once.py`: one app for an account, links handed over | 10 of 10, X11 |
| `reminder.py`: the daily reminder | 11 of 11, X11 |
| `doors.py`: who may come in by the helpers' sockets, and a helper that starts the app | 10 of 10, X11. "Started by a browser" is only tried where no browser started it |
| `host.py`: the toolkit's window: secret copies, drops, idle time | 27 of 27 on each of X11 and Wayland (there with sanitizers) |
| `a11y.py`: screen readers | 25 of 25; 11 of 11 copies broken on purpose are seen |
| The toolkit's own `linux_shell_tests` | 57 of 58; the one that fails does so on `vulti/ui-all` 93b6799b too |
| `services.py`: keyring, session, notices, portal, Wi-Fi | keyring 13 of 13 (1,200 sessions, each with a key of its own), its plain way 3 of 3, Wi-Fi Join 11 of 11 before a stand-in, the others 23 of 23 |
| `keyring_broken.py` | 6 copies broken on purpose, each seen |
| `blood/ui_app/walk.sh`, `never.py` with this program | 489 lines, none wrong; three saves over a disk that never answers: the vault is gone from memory after 12 to 13 s |
| `linux/ui_shell/old_pc.sh` | no instruction of AVX in the app, the helpers and libwgpu_native.so |
| `package-deb.sh`, `package-rpm.sh` | 14 of 14 and 10 of 10. The .rpm by rpm on Ubuntu, without its dependencies: Fedora's servers are out of this machine's reach |

**Not done, and not to be read as done:** the comparison with the released app in time, memory and disk (nothing measured yet; packages here: 7.6 MB against 80.2 MB); broken copies for every check but `a11y.py` and the keyring's; Wi-Fi Join before a real NetworkManager; a run on a PC without AVX; a real polkit question, real logind, a real portal dialog, a real graphics card.
**Owed in the app:** TPM keys (the keyring alone today); the network's identity in the keyring (a file of the app's folder today); other pictures than the app's own PNG, photos of codes, camera; PDF; the web (help pages, breach check); browsers' registration; accounts of one computer; Wi-Fi Join's button (its half here is done: `linux_shell.wifi`); the keys Ctrl+N, F, L and comma; the crash switches of `reports/crash/switch-off.md`, which must not hide a helper's program file from the check at the sockets.

## The bar: the released Linux app against the 221 rows

Read from the source at `3f6bfc16`, not run. Every row with the place it was read: `released-rows.tsv`.

| The released Linux app | Rows |
|---|--:|
| has it | 165 |
| has it in another form | 32 |
| lacks it | 18: 16, 42, 49, 86, 87, 90, 116, 157, 160, 172 to 178, 180, 181 |
| Apple's alone | 6: 118, 192, 194 to 197 |

So **197 rows are owed**. The rows it lacks: where the shared screens have them they stay (42, 49, 90 as far as Linux can read text, 157, 160, 172, 173, the SSH agent 175 to 181). None is counted as a debt.
What it has beyond the 221: `released-only.md` (Wi-Fi Join, the keys Ctrl+N, F, L and comma, a reminder when the app is not running, `otpauth://` links, the list of browsers, Flatpak browsers, a folder shared between accounts, Paste on the Scan page, Take Photo).
It ships as .deb and .rpm. It has no AppImage, no Flatpak, no tray item (but for the reminder where no notification service runs), no start at login and no updater, so none is owed.

## What the Blood app does on Linux today

`vulti-ui walk` (scripts, no window) and `vulti-ui window FOLDER` over a test folder. What is a stand-in there:

| Piece | Today on Linux | Wanted: what the released app does |
|---|---|---|
| Device keys | software keys in a file `test-key` | TPM 2.0, else the system keyring; the first that works is recorded and kept |
| Is it you? | always yes | polkit, action `org.vulti.desktop.verify`: the account's password, or a finger if PAM allows |
| Locking by the system | nobody tells | logind (lock, sleep, another session) and the screen saver's signal |
| Clipboard | the app's own scrap | the desktop's, marked as a password, cleared after 60 s and at the end |
| Files, folders, Trash | folders `open/` and `saved/` | the desktop's dialogs, by the portal |
| Links, mail | noted, not opened | `xdg-open` |
| Dates, sizes, language | made-up forms, English | by the person's locale |
| Settings of the app | files in the folder | the same, in the app's own folder |
| Reminder | nothing | `org.freedesktop.Notifications`; a systemd timer when the app is not running |
| Browser and agent helpers | no door is opened on Linux | the socket in `$XDG_RUNTIME_DIR/vulti`, the caller checked by account and program file |
| Browser registration | the Mac's folders | Chrome, Chromium, Brave, Edge, Firefox; Flatpak Chromium by a wrapper |
| Accounts on one computer | none | `/var/lib/vulti/shared` |
| Camera | none | V4L2 |
| A code or text in a picture | Blood reads QR module by module, not in a photo | ZXing: the packages session's port (`blood/pkg_zxing`) |
| PDF preview | none | PDFBox. The packages session advises against a port. Proposed: the desktop's own viewer is NOT used, since it would need a decrypted copy on disk; a PDF says "No preview. Use Export" until this is decided |
| Another device | tailcat and Blood's own Bonjour, both real | the same |
| Second start | nothing | hands its link over, and the first comes to the front |
| Wi-Fi Join | no button | NetworkManager |

## What the toolkit's Linux host lacks

`pkg/ui/linux` at `vulti/ui-all` 93b6799b. It compiles here with clang 23 and draws 240 frames without a window on software Vulkan (its own smoke test, all checks passing).

| Piece | State there | Plan |
|---|---|---|
| X11, Wayland, HiDPI by whole and `Xft.dpi` scales, dead keys and Compose | there | test |
| Fractional scales on Wayland | whole steps only | after the rest |
| Copying a secret | refused | **written**: marked for clipboard managers, a time limit that runs in sleep, every buffer wiped |
| Files dropped on the window | none | **written** for X11 and Wayland |
| Idle time | none | **written** |
| Dark setting | none | **half written**: the toolkit takes it, the app must listen to the portal |
| Input methods (Chinese, Japanese, Korean) | Wayland's protocol file is missing, X11 has nothing | Wayland: add it. X11: IBus over D-Bus, to be costed |
| Keeping the window out of screen pictures | none; Linux has no such call. The released app does it on Windows alone | nothing owed |
| Menu bar | the system's own only on a Mac | the screens' own menus; the four keys above in the app |
| Files by dialog, notifications, keyring | not a toolkit's | the app, over D-Bus |
| Screen readers (AT-SPI) | off | decision 57: names, roles, keyboard, no crash. After the rest |

Since this table was written: copying, drops, idle time, the dark setting, a second start and screen readers run and are tested (above). The input method's protocol for Wayland is in, not tested. Branch `vulti/ui-linux` of vultisig/blood.

## How it is built

`linux/ui_shell/workspace.sh` makes `blood/ui_app`'s workspace and puts the Linux files in the places the Mac's go (`blood/ui_app/on_mac`): the program's start, the keys, the host, the watch for locking, the helpers' door. `blood/ui_app` and `blood/ui_shell` are not changed; what must change there goes as a patch to the coordinating session.
D-Bus: a Blood package of its own, `linux/ui_shell/dbus`; not compared with dbus-java yet, the released app's library. The toolkit's part for screen readers links the system's libdbus-1.
The keyring by the Secret Service over D-Bus, the TPM by its device file: no libsecret, no tpm2-tss. **Key handling is not changed**: the same keys, kept as the released app keeps them. Whether the Blood app may read what the released app stored is the owner's question; until it is answered the app uses names and folders of its own, as the Mac's does.

**One foreign library ships:** `libwgpu_native.so`, 6.0 MB stripped, which the toolkit draws through (decision 62; MIT or Apache-2.0, its crates' licences in `linux/pkg/files/copyright`). Still to be costed: a renderer of our own over Vulkan, and a smaller build of this one (it has Vulkan and OpenGL in it).

## Any PC

Blood builds for processors with AVX2 unless told otherwise, and such a program ends at once on one without. `linux/ui_shell/build.sh` builds the app and its helpers for x86-64-v2 in a cache of its own; `old_pc.sh` reads the finished programs, and `linux/pkg/build.sh` packs none that it refuses. What this costs in speed is not measured.

## Packages

`linux/pkg/`: .deb and .rpm, as the released app's, checked against its `test-packages.sh`: install, install again, remove, purge. Names are the experiment's own, so that it can be installed beside the released app.

## Proof

- Every owed row: driven in a real window under Xvfb and under a headless Wayland compositor, by keys and clicks, with a private D-Bus, a real keyring daemon, a software TPM and stand-ins for logind, NetworkManager and polkit's dialog, said so where one is used.
- The released app is built from source here and run beside it: same vault, same steps, medians of 5, time, memory, disk.
- This machine has 4 processors, no graphics card, no camera, no TPM, no fingerprint reader and no person's desktop. **Drawing is by software here, for both apps**: frame times are not a claim about a real computer. What needs a real desktop will be listed for the owner.

## Order

1. The app in a window, with the desktop's clipboard, drops and dark setting.
2. D-Bus; locking; keys; polkit; dialogs; notifications.
3. Packages, installed in a clean system. **Then the milestone "runs as a packaged desktop app".**
4. The helpers' door and browsers; accounts; camera; Wi-Fi.
5. The row table, `rows.tsv`, and the comparison with the released app.

## Tools fetched for this (decision 59)

| What | From | Version | SHA-256 |
|---|---|---|---|
| Blood, the seed | github.com/anomalyco/blood, release | 0.0.23 linux-x86_64 | `22bc7b4896607dfc0d69dab91db54416b94367b81646e77d12054f682866ec9a`, as its SHA256SUMS says |
| wgpu-native, source | github.com/gfx-rs/wgpu-native | v29.0.1.1, `6aed50955d934ac36049ba8d002034841633ae02` | the library built here: `b3be3a6b8f198d3cacec6a50b745885266cb4f4e0b2287fd61c3d52e37de4de3` |
| clang 23.1.8 | apt.llvm.org, noble | signed by its key 6084F3CF...AF4F7421 | apt's check |
| Headers of Wayland, xcb, xkbcommon, HarfBuzz, Fontconfig, D-Bus; Mesa's software Vulkan; Weston, Sway, xdotool, wl-clipboard, GNOME Keyring, polkit, swtpm, python3-dbusmock, IBus | Ubuntu 24.04 | the archive's | apt's check |
| The crates its lock file pins; Rust 1.93.1 | crates.io, rustup | locked | cargo's check |
| fonttools, skia-pathops: the symbols' font | PyPI | 4.61.1, 0.9.0 | `64102ca8...`, `6a844c95...` |
| wayland-protocols-wlr, for a test's pointer | crates.io | 0.3.9 | `efd94963...` |
| wayland-protocols, at-spi2, tesseract, patchelf, rpm, debootstrap, wmctrl, xterm | Ubuntu 24.04 | the archive's | apt's check |
| A clean Ubuntu 24.04, by debootstrap | archive.ubuntu.com | noble | the archive's keys |
| What the released app's build asks for | Maven Central by Google's mirror, Google's Maven | its own lock | gradle's |
