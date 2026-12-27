#!/bin/sh
# workspace.sh FOLDER      blood/ui_app's workspace, made the iPhone app: another entry, and the toolkit of branch vulti/ui-ios.
# Needs what blood/ui_app/workspace.sh needs: BLOOD_SRC, a clone of vultisig/blood that has PIN below, and BLOOD_STD_STORE.
# UI_TREE=FOLDER takes the toolkit from a checkout as it lies there, for whoever works on it. VB_LOOK: below.
set -eu
# vulti/ui-ios.
PIN=65272463328f999692bd0cf92cf01e95757fe1a1
here=$(cd "$(dirname "$0")" && pwd) to=${1:?the folder to make}; root=$here/../..
# The stand-ins of core/, not the Mac's: VB_FOR is what the app's own script asks.
# The look: the owner's red for every Blood app, a patch of screens/look.blood that goes onto the workspace's copy alone.
# VB_LOOK=<another patch of blood/ui_app/screens/look.blood>, or VB_LOOK=none for the screens as the repository has them.
look=${VB_LOOK:-$root/reports/handoff/ios/red-look-1/red-palette.patch}
mkdir -p "$to"
if [ "$look" = none ]; then set --; else sed 's#\([ab]\)/blood/ui_app/#\1/#' "$look" > "$to/look.patch"; set -- "$to/look.patch"; fi
VB_FOR=ios UI_REV=${UI_REV:-$PIN} "$root/blood/ui_app/workspace.sh" "$to" "$@"; to=$(cd "$to" && pwd)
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
