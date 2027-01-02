#!/bin/sh
# The demo's wasm: the app's workspace (blood/ui_app/workspace.sh) with blood/web and blood/page put in, built for wasm32.
#   BLOOD_SRC=<vultisig/blood at the toolkit's pin> BLOOD_STD_STORE=<its std> build.sh <folder for the workspace> [--dev]
# The commit is cut here: how short git's own %h is depends on how much the clone holds, and the page would not be the same bytes from two clones.
# Nothing is downloaded. blood/ui_app is not changed: its copy in the workspace gets a folder more and another manifest.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
W=${1:?the workspace folder}; how=${2:---release}
if [ ! -d "$W/app" ] || [ -z "${KEEP:-}" ]; then VB_FOR=web "$here/../blood/ui_app/workspace.sh" "$W"; git -C "$here" rev-parse HEAD | cut -c1-9 > "$W/app-commit"; fi
rm -rf "$W/page" "$W/app/web"
cp -R "$here/blood/page" "$W/page"
cp -R "$here/blood/web" "$W/app/web"
# The version that the other apps show, from the one place for it.
version=$(sed -n 's/^VERSION=//p' "$here/../release/version"); : "${version:?release/version names none}"; export version
sed -i "s/^const VERSION: str = \"wasm\"$/const VERSION: str = \"$version\"/" "$W/app/web/stand_ins.blood"
# Draw watch status with the same Blood paths as the standalone watch.
mkdir -p "$W/watch/layout" "$W/watch/view"
cp "$here"/../watch/layout/*.blood "$W/watch/layout/"
cp "$here"/../watch/view/*.blood "$W/watch/view/"
cp "$here"/blood/shell/*.blood "$W/shell/ui_shell/"
# The way to devices elsewhere, for a program with one thread. The other apps have the road's.
mkdir -p "$W/blood/net/iroh/page"; cp "$here"/../blood/net/iroh/page/*.blood "$W/blood/net/iroh/page/"; rm "$W"/blood/net/iroh/page/*_tests.blood
# One file more in the workspace's copy of the toolkit: the app's own text measuring answered by the canvas.
cp "$here"/blood/ui/*.blood "$W/pkg/ui/"
python3 - "$W" <<'P'
import sys
from pathlib import Path
w = Path(sys.argv[1])
f = w / "app/package.blood"
t = f.read_text()
# A release build takes the runtime's switches out of the environment (in_release/no_switches.c). A page gives a module no environment, and there is no C
# library here to compile that with; what was built is looked at below.
t = t.replace('common: Link { c_sources: ["no_switches.c"] }, ', '')
assert "no_switches" not in t
f.write_text(t)
if '"page"' not in t:
    t = t.replace('        Dep { name: "image" }\n', '        Dep { name: "image" }\n        Dep { name: "page", allow_ffi: true }\n', 1)
    t = t.replace('symbols: ["vc_*"', 'symbols: ["vd_*", "vc_*"', 1)
    assert '"page"' in t and '"vd_*"' in t
    f.write_text(t)
if '"watch_view"' not in t:
    t = t.replace('        Dep { name: "page", allow_ffi: true }', '        Dep { name: "page", allow_ffi: true }\n        Dep { name: "watch_layout" }\n        Dep { name: "watch_view" }', 1)
    assert '"watch_view"' in t
    f.write_text(t)
if '"iroh_page"' not in t:
    t = t.replace('        Dep { name: "page", allow_ffi: true }', '        Dep { name: "page", allow_ffi: true }\n        Dep { name: "iroh_page", caps: [.Fs, .Random], allow_ffi: true }', 1)
    assert '"iroh_page"' in t
    f.write_text(t)
f = w / "workspace.blood"
t = f.read_text()
if '"page"' not in t: t = t.replace('"app"] }', '"page", "app"] }')
if '"watch/view"' not in t: t = t.replace('"page", "app"] }', '"watch/layout", "watch/view", "page", "app"] }')
assert '"watch/view"' in t and '"watch/layout"' in t
f.write_text(t)
P
cd "$W"
case $how in --dev) set -- --dev ;; *) set -- --release --opt "${OPT:-z}" ;; esac
blood build app.web --target wasm32-unknown-unknown --emit cdylib ${VB_PACKAGED:+--strip-blame} "$@" -o "$W/demo.wasm"
# The same again with its functions' names, for one question alone: whose work is in it (checks/notices/parts.txt).
blood build app.web --target wasm32-unknown-unknown --emit cdylib "$@" --symbols -o "$W/named.wasm"
python3 "$here/../checks/notices/parts.py" linked wasm "$W/named.wasm"; rm "$W/named.wasm"
python3 - "$W/demo.wasm" "$how" <<'P'
import os, re, sys
b = open(sys.argv[1], "rb").read()
found = sorted(set(re.findall(rb"BLOOD_(?:RT|PROFILE|UI)_[A-Z_]+|getenv|environ_(?:sizes_)?get", b)))
if found and sys.argv[2] != "--dev": sys.exit(f"demo.wasm asks for an environment: {found}")
if os.environ["version"].encode() not in b: sys.exit("demo.wasm does not name the version of release/version")
P
# The small module that hides a key in a picture (blood/hide): the port's own files beside it, built for speed.
rm -rf "$W/hiding"; mkdir -p "$W/hiding/hide"; cp "$here"/blood/hide/*.blood "$W/hiding/hide/"
(cd "$here/../blood/picture_key" && cp -R base gallery mod.blood embed.blood read.blood "$W/hiding/hide/")
echo 'Workspace { members: ["hide"] }' > "$W/hiding/workspace.blood"
(cd "$W/hiding" && blood build hide --target wasm32-unknown-unknown --emit cdylib --release ${VB_PACKAGED:+--strip-blame} --opt 3 -o "$W/hide.wasm")
ls -l "$W/demo.wasm" "$W/hide.wasm"
# The page says what it was made with. VB_MADE_NOTE: what else is to be said of that, such as that a pin is not final.
VB_MADE="Made with $(BLOOD_OFFLINE=1 blood --version | sed 's/, store.*/)/')${UI_REV:+, toolkit $(printf %.9s "$UI_REV")}${VB_MADE_NOTE:+: $VB_MADE_NOTE}"; export VB_MADE
# VB_PAGE: the page to put them in and stamp, in the place of this checkout's (release/wasm.sh).
[ "$how" = --dev ] || { cp "$W/demo.wasm" "$W/hide.wasm" "${VB_PAGE:-$here/page}/"; python3 "$here/stamp.py" "$(cat "$W/app-commit")"; }
