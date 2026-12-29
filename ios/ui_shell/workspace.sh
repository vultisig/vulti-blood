#!/bin/sh
# workspace.sh FOLDER      blood/ui_app's workspace, made the iPhone app: another entry, and the toolkit of branch vulti/ui-ios.
# Needs what blood/ui_app/workspace.sh needs: BLOOD_SRC, a clone of vultisig/blood that has PIN below, and BLOOD_STD_STORE.
# UI_TREE=FOLDER takes the toolkit from a checkout as it lies there, for whoever works on it. VB_LOOK: below.
set -eu
# vulti/ui-ios.
PIN=1137f818ee1494694910052c954876118d981875
here=$(cd "$(dirname "$0")" && pwd) to=${1:?the folder to make}; root=$here/../..
# Select the host before changing the output folder. A working tree may
# have different package dependencies from the default iOS revision.
if [ -n "${UI_TREE:-}" ]; then
    UI_TREE=$(cd "$UI_TREE" && pwd)
    test -f "$UI_TREE/pkg/ui/ios/BloodView.m" || { echo "UI_TREE lacks BloodView.m" >&2; exit 1; }
    BLOOD_SRC=$UI_TREE
    UI_REV=HEAD
fi
: "${BLOOD_SRC:?a local copy of the fork}"
UI_REV=$(git -C "$BLOOD_SRC" rev-parse --verify "${UI_REV:-$PIN}^{commit}")
git -C "$BLOOD_SRC" cat-file -e "$UI_REV:pkg/ui/ios/BloodView.m" 2>/dev/null || {
    echo "UI_REV $UI_REV lacks BloodView.m" >&2
    exit 1
}
export BLOOD_SRC UI_REV
# The stand-ins of core/, not the Mac's: VB_FOR is what the app's own script asks.
# The shared screens already have the red palette. VB_LOOK can apply an optional
# palette patch to this workspace alone, with paths relative to the repository.
look=${VB_LOOK:-none}
mkdir -p "$to"
if [ "$look" = none ]; then set --; else sed 's#\([ab]\)/blood/ui_app/#\1/#' "$look" > "$to/look.patch"; set -- "$to/look.patch"; fi
# What a phone needs of blood/ui_app and is not there yet: patches for the coordinating session, written against the repository's root, in their order, onto
# the workspace's copy alone. Of stage-2 the first three are in blood/ui_app; the fourth, the id, is not. VB_APP_PATCHES=<a folder of N-app-*.patch> for others.
if [ -n "${VB_APP_PATCHES:-}" ]; then patches=$VB_APP_PATCHES/[0-9]*-app-*.patch; else patches=$root/reports/handoff/ios/stage-2/4-app-own-name.patch; fi
for p in $patches; do
    [ -f "$p" ] || continue
    sed 's#\([ab]\)/blood/ui_app/#\1/#' "$p" > "$to/$(basename "$p")"; set -- "$@" "$to/$(basename "$p")"
done
VB_FOR=ios "$root/blood/ui_app/workspace.sh" "$to" "$@"; to=$(cd "$to" && pwd)
if [ -n "${UI_TREE:-}" ]; then
    for package in ui color gpu motion; do
        [ -d "$to/pkg/$package" ] || continue
        rm -rf "$to/pkg/$package"
        cp -R "$UI_TREE/pkg/$package" "$to/pkg/$package"
    done
fi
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
cp "$here/idle.blood" "$here/format.blood" "$here/links.blood" "$here"/*_tests.blood "$here/phone_walk.blood" "$to/app/"
