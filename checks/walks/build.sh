#!/bin/sh
# The walker as a program: the app's own workspace (blood/ui_app/workspace.sh), with the files of walker/ in it.
# With the mends of mends/ in the app (AS_IS=1: without), so that a walk goes on past what is known and not mended on main yet.
#   build.sh <a workspace of its own> <program> [--check | --debug]      BLOOD_SRC, BLOOD_STD_STORE as workspace.sh wants them
# VB_MADE=1: the workspace is there, and only the walker's files are new.
set -eu
here=$(cd "$(dirname "$0")" && pwd); ws=${1:?the workspace}; out=${2:?the program}; how=${3:-}
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
[ -n "${VB_MADE:-}" ] || "$here/../../blood/ui_app/workspace.sh" "$ws" $([ -n "${AS_IS:-}" ] || ls "$here"/mends/*.patch 2> /dev/null)
rm -rf "$ws/app/walks"; mkdir "$ws/app/walks"; cp "$here"/walker/*.blood "$ws/app/walks/"
cd "$ws"
# The workspace is new each time; what was compiled of it before is kept in a store of our own (blood/ui_app/db.sh).
db=$("$here/../../blood/ui_app/db.sh" "walks${how:---release}" "$ws"); [ -z "$db" ] || export BLOOD_DB=$db
case $how in
    --check) blood check app ;;
    --debug) blood build app.walks.main -o "$out" ;;
    *) blood build app.walks.main --release --symbols -o "$out" ;;
esac
