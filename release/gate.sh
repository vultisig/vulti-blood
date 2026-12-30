#!/bin/sh
# release/gate.sh TEST-PROGRAM WORK      the gate's check of the build switch (blood/ui_app/slow.sh runs it). Red when something of a test is back in a release
# build of the shared app, and red when the check itself has gone blind.
#   TEST-PROGRAM   the app as the gate has just built it (a test build): the check must FIND the tests' things in it
#   WORK           a folder to make: the same app assembled with VB_KIND=release and built, in which it must find NONE
# Needs what blood/ui_app/workspace.sh needs. The names are the gate's own, for nobody. A platform's own doors are its release build's to find
# (release/build.sh PLATFORM); this is the code they all share.
set -eu
here=$(cd "$(dirname "$0")" && pwd); program=${1:?the test build}; work=${2:?a folder to make}
python3 "$here/check.py" --must-find 10 gate "$program" > "$work.blind" 2>&1 || { tail -3 "$work.blind"; echo "release gate: the check finds too little in a test build: it has gone blind"; exit 1; }
rm -rf "$work"
VB_KIND=release VB_GATE=1 VULTI_APP_NAME="Vulti Gate" VULTI_BUNDLE_ID=org.vulti.gate VULTI_HOST_NAME=org.vulti.gate.host VULTI_TEAM=GATE000000 \
    sh "$here/../blood/ui_app/workspace.sh" "$work" > "$work.log" 2>&1 || { tail -5 "$work.log"; exit 1; }
(cd "$work" && blood build app.main --release -o "$work/app-release") > "$work.log" 2>&1 || { grep -v '^$' "$work.log" | head -20; exit 1; }
python3 "$here/check.py" gate "$work/app-release" || { echo "release gate: a release build holds what it may not"; exit 1; }
rm -rf "$work" "$work.log" "$work.blind"
