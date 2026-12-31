# The Linux app

An experiment for test vaults: no cryptographer has read it. What works and what is owed: `reports/linux/plan.md`, `reports/linux/rows.tsv`.

| Folder | What |
|---|---|
| `ui_shell/` | the app: `blood/ui_app`'s screens with Linux's own files (`on_linux/`), D-Bus (`dbus/`), keyring, polkit, portal, NetworkManager (`shell/`) |
| `pkg/` | the .deb and the .rpm |
| `../checks/linux/` | the checks: each file's first lines say how it is run |

## Build

Needs clang 23, lld, the headers of Wayland, xcb, xkbcommon, HarfBuzz, FreeType, Fontconfig and D-Bus, `libwgpu_native.so` with its headers in `/usr/local`, and a clone of the Blood fork.

```sh
# 1. The compiler and its own std.
export BLOOD_SRC=<clone of vultisig/blood> UI_REV=<the toolkit's commit>
(cd <a checkout of release/pins' BLOOD_COMPILER, not of $UI_REV: its std is an older one> && env -u BLOOD_STD_STORE blood build --std-store <std>)
export BLOOD_STD_STORE=<std>
# 2. The app and its two helpers, for any 64-bit PC since about 2009. About ten minutes.
sh linux/ui_shell/build.sh <out>
# 3. The symbols' font (fonttools 4.61.1, skia-pathops 0.9.0), beside words/ and version in a folder RES.
python3 linux/ui_shell/symbols.py android/ui_shell/res/drawable RES/symbols.otf
# 4. The browser extension under this app's own name and id, beside the rest in RES; then the packages.
python3 mac/ui-shell/extension/own.py make RES/extension
sh linux/pkg/build.sh <out>/vulti-blood <out>/helpers RES /usr/local/lib/libwgpu_native.so <packages>
```

The version is `release/version`'s. For arm64, from this machine (`arm64.sh` names what it needs; the library is the one of its archive, `release/pins`):

```
sh linux/pkg/arm64.sh <a64> <wgpu-native for aarch64, unpacked>
BLOOD_CC=<a64>/cc ARCH=arm64 sh linux/ui_shell/build.sh <out>
SYSROOT=<a64>/sys ARCH=arm64 sh linux/pkg/build.sh <out>/vulti-blood <out>/helpers RES <wgpu>/lib/libwgpu_native.so <packages>
```

Built so on 30 December 2026 with Blood 0.0.25 (`f81cf33e`) and the toolkit `dddb5f9b` (`vulti/review-linux-0.0.25`). `workspace.sh` picks an older toolkit when `UI_REV` is not set.

## What moves

The home moves while it can be seen, as on the other computers. On a PC without a graphics driver, where the processor draws everything (Mesa's lavapipe), its rings set off and then rest, for else they would keep the processor busy for ever; what ends by itself, as the flight to the next page, plays there too. So on Windows. For who asked the desktop for less motion nothing of it moves.

In a minimised window it stands still too, and the app looks twice a second whether it is seen again: X11's `_NET_WM_STATE_HIDDEN` and Wayland's `suspended` say so (`blood_linux_out_of_sight`). Both from the toolkit's branch `vulti/linux-hidden` on; with an older one the home stands still where the processor draws, and a minimised window goes on. A window that others cover on X11 goes on, for X11 does not say it.

## Where things lie

| | |
|---|---|
| The vault, settings | `$XDG_DATA_HOME/vulti-blood`, for this account alone (0700) |
| The device's keys, the network's identity | the system's keyring |
| The helpers' sockets | `$XDG_RUNTIME_DIR/vulti-blood` |
| Which helper a browser may start | one file in each browser's own folder, written at every start (`on_linux/browsers_linux.blood`) |
| What accounts of one computer share | `/var/lib/vulti-blood/shared` |
