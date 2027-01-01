#!/bin/sh
# release/gate.sh TEST-PROGRAM WORK      the gate's check of the build switch (blood/ui_app/slow.sh runs it). Red when something of a test is back in a release
# build of the shared app, and red when the check itself has gone blind.
#   TEST-PROGRAM   the app as the gate has just built it (a test build): the check must FIND the tests' things in it
#   WORK           a folder to make: the Mac app assembled with VB_KIND=release and compiled to IR, in which it must find NONE
# Needs what blood/ui_app/workspace.sh needs. The names are the gate's own, for nobody. A platform's own doors are its release build's to find
# (release/build.sh PLATFORM); this is the code they all share.
set -eu
here=$(cd "$(dirname "$0")" && pwd); program=${1:?the test build}; work=${2:?a folder to make}
python3 "$here/check.py" --must-find 10 gate "$program" > "$work.blind" 2>&1 || { tail -3 "$work.blind"; echo "release gate: the check finds too little in a test build: it has gone blind"; exit 1; }
rm -rf "$work"
# The names a release build has are those the installed app is found by (release/installed).
python3 "$here/names.py" --installed || { echo "release gate: a name in own_name.blood is not the installed app's"; exit 1; }
# The Mac app, as push.sh compiles it on any system (its IR): on_mac/real_app.blood reaches every screen, which the stand-in app of other systems does not.
VB_FOR=macos VB_KIND=release VB_GATE=1 VULTI_TEAM=GATE000000 VULTI_CHROME_ID=- VULTI_EDGE_ID=- \
    sh "$here/../blood/ui_app/workspace.sh" "$work" > "$work.log" 2>&1 || { tail -5 "$work.log"; exit 1; }
(cd "$work" && blood build app.main --target macos-arm64 --emit ir -o "$work/ir") > "$work.log" 2>&1 || { grep -v '^$' "$work.log" | head -20; exit 1; }
[ "$(find "$work/ir" -type f | xargs cat | wc -c)" -gt 20000000 ] || { echo "release gate: the release build's IR is too small to be the app"; exit 1; }
python3 "$here/check.py" gate "$work/ir" || { echo "release gate: a release build holds what it may not"; exit 1; }
# The same with the direct way on, and with all ways at once: the build stops at either, and the check finds both.
kind=$work/app/core/build_kind.blood
for x in IROH_DIRECT WAYS; do
    sed "s/^pub const $x: bool = false\$/pub const $x: bool = true/" "$kind" > "$work.kind"; ! cmp -s "$kind" "$work.kind"
    ! (vb_root=$here/..; VB_KIND=release; . "$here/lib.sh"; vb_unread_off "$work.kind") 2> /dev/null || { echo "release gate: the build does not stop at $x"; exit 1; }
done
sed -i.was 's/^pub const \(IROH_DIRECT\|WAYS\): bool = false$/pub const \1: bool = true/' "$kind"; rm "$kind.was"; [ "$(grep -c '^pub const [A-Z_]*: bool = true$' "$kind")" -ge 3 ]
rm -rf "$work/ir"; (cd "$work" && blood build app.main --target macos-arm64 --emit ir -o "$work/ir") > "$work.log" 2>&1 || { grep -v '^$' "$work.log" | head -20; exit 1; }
if python3 "$here/check.py" gate "$work/ir" > "$work.direct" || ! grep -q "'iroh may go directly'" "$work.direct" || ! grep -q "'all ways at once'" "$work.direct"; then tail -3 "$work.direct"; echo "release gate: a release build with what nobody has read is let through"; exit 1; fi
rm -rf "$work" "$work.log" "$work.blind" "$work.direct" "$work.kind"
