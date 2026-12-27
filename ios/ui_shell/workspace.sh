#!/bin/sh
# workspace.sh FOLDER      blood/ui_app's workspace, made the iPhone app: another entry, and the toolkit of branch vulti/ui-ios.
# Needs what blood/ui_app/workspace.sh needs: BLOOD_SRC, a clone of vultisig/blood that has PIN below, and BLOOD_STD_STORE.
# UI_TREE=FOLDER takes the toolkit from a checkout as it lies there, for whoever works on it.
set -eu
# vulti/ui-ios.
PIN=5e6cd28346785fc06cf321a22cd816fa10cbc10d
here=$(cd "$(dirname "$0")" && pwd) to=${1:?the folder to make}; root=$here/../..
# The stand-ins of core/, not the Mac's: VB_FOR is what the app's own script asks.
VB_FOR=ios UI_REV=${UI_REV:-$PIN} "$root/blood/ui_app/workspace.sh" "$to"; to=$(cd "$to" && pwd)
if [ -n "${UI_TREE:-}" ]; then rm -rf "$to/pkg/ui"; cp -R "$UI_TREE/pkg/ui" "$to/pkg/ui"; fi
python3 - "$to/app/package.blood" "$here/package.blood" <<'P'
import re, sys
had = open(sys.argv[1]).read(); mine = open(sys.argv[2]).read()
deps = "\n".join(l for l in had.splitlines() if l.strip().startswith("Dep {"))
symbols = re.search(r"symbols: \[(.*?)\]", had, re.S).group(1)
open(sys.argv[1], "w").write(mine.replace("@DEPS@", deps).replace("@SYMBOLS@", symbols))
P
cp "$here/entry.blood" "$to/app/main.blood"; rm -f "$to/app/core/real_app.blood" "$to/app/core/watched.blood"     # what only the window's loop calls
rm -rf "$to/app/tests"     # they ask for the desktop's main.blood, and run with it
cp "$here"/*_tests.blood "$here/phone_walk.blood" "$to/app/"
