#!/bin/sh
# workspace.sh FOLDER      blood/ui_app's workspace, made the iPhone app: another entry, and the toolkit of branch vulti/ui-ios.
# Needs what blood/ui_app/workspace.sh needs: BLOOD_SRC, a clone of vultisig/blood that has PIN below, and BLOOD_STD_STORE.
# UI_TREE=FOLDER takes the toolkit from a checkout as it lies there, for whoever works on it. VB_LOOK: below.
set -eu
# vulti/ui-ios.
PIN=1137f818ee1494694910052c954876118d981875
here=$(cd "$(dirname "$0")" && pwd) to=${1:?the folder to make}; root=$here/../..
# The stand-ins of core/, not the Mac's: VB_FOR is what the app's own script asks.
# The look: the owner's red for every Blood app, a patch of screens/look.blood that goes onto the workspace's copy alone.
# VB_LOOK=<another patch of blood/ui_app/screens/look.blood>, or VB_LOOK=none for the screens as the repository has them.
look=${VB_LOOK:-$root/reports/handoff/ios/red-look-1/red-palette.patch}
mkdir -p "$to"
if [ "$look" = none ]; then set --; else sed 's#\([ab]\)/blood/ui_app/#\1/#' "$look" > "$to/look.patch"; set -- "$to/look.patch"; fi
# What a phone needs of blood/ui_app and is not there yet: patches for the coordinating session, written against the repository's root, in their order, onto
# the workspace's copy alone. Of stage-2 the first three are in blood/ui_app; the fourth, the id, is not. VB_APP_PATCHES=<a folder of N-app-*.patch> for others.
if [ -n "${VB_APP_PATCHES:-}" ]; then patches=$VB_APP_PATCHES/[0-9]*-app-*.patch; else patches=$root/reports/handoff/ios/stage-2/4-app-own-name.patch; fi
for p in $patches; do
    [ -f "$p" ] || continue
    sed 's#\([ab]\)/blood/ui_app/#\1/#' "$p" > "$to/$(basename "$p")"; set -- "$@" "$to/$(basename "$p")"
done
VB_FOR=ios UI_REV=${UI_REV:-$PIN} "$root/blood/ui_app/workspace.sh" "$to" "$@"; to=$(cd "$to" && pwd)
if [ -n "${UI_TREE:-}" ]; then rm -rf "$to/pkg/ui"; cp -R "$UI_TREE/pkg/ui" "$to/pkg/ui"; fi
python3 - "$to/app/package.blood" "$here/package.blood" <<'P'
import re, sys
had = open(sys.argv[1]).read(); mine = open(sys.argv[2]).read()
deps = "\n".join(l for l in had.splitlines() if l.strip().startswith("Dep {"))
symbols = re.search(r"symbols: \[(.*?)\]", had, re.S).group(1)
open(sys.argv[1], "w").write(mine.replace("@DEPS@", deps).replace("@SYMBOLS@", symbols))
P
cp "$here/this_os.blood" "$to/app/core/"     # whose words and steps the screens say (blood/ui_app/core/os.blood)
cp "$here/entry.blood" "$to/app/main.blood"; rm -f "$to/app/core/real_app.blood" "$to/app/core/by_words.blood" "$to/app/core/watched.blood"     # what only the window's loop calls
rm -rf "$to/app/tests"     # they ask for the desktop's main.blood, and run with it
cp "$here"/*_tests.blood "$here/phone_walk.blood" "$to/app/"
