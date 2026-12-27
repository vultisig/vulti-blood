#!/bin/sh
# The demo's wasm: the app's workspace (blood/ui_app/workspace.sh) with blood/web and blood/page put in, built for wasm32.
#   BLOOD_SRC=<vultisig/blood at the toolkit's pin> BLOOD_STD_STORE=<its std> build.sh <folder for the workspace> [--dev]
# Nothing is downloaded. blood/ui_app is not changed: its copy in the workspace gets a folder more and another manifest.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
W=${1:?the workspace folder}; how=${2:---release}
if [ ! -d "$W/app" ] || [ -z "${KEEP:-}" ]; then "$here/../blood/ui_app/workspace.sh" "$W"; fi
rm -rf "$W/page" "$W/app/web"
cp -R "$here/blood/page" "$W/page"
cp -R "$here/blood/web" "$W/app/web"
python3 - "$W" <<'P'
import sys
from pathlib import Path
w = Path(sys.argv[1])
f = w / "app/package.blood"
t = f.read_text()
if '"page"' not in t:
    t = t.replace('        Dep { name: "image" }\n', '        Dep { name: "image" }\n        Dep { name: "page", allow_ffi: true }\n', 1)
    t = t.replace('symbols: ["vc_*"', 'symbols: ["vd_*", "vc_*"', 1)
    assert '"page"' in t and '"vd_*"' in t
    f.write_text(t)
f = w / "workspace.blood"
t = f.read_text()
if '"page"' not in t: f.write_text(t.replace('"app"] }', '"page", "app"] }'))
P
cd "$W"
case $how in --dev) set -- --dev ;; *) set -- --release --opt "${OPT:-z}" ;; esac
blood build app.web --target wasm32-unknown-unknown --emit cdylib "$@" -o "$W/demo.wasm"
ls -l "$W/demo.wasm"
[ "$how" = --dev ] || { cp "$W/demo.wasm" "$here/page/demo.wasm"; python3 "$here/stamp.py" "$(git -C "$here" log -1 --format=%h -- ../blood/ui_app)"; }
