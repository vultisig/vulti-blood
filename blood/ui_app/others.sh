#!/bin/sh
# The Windows and the Android app, looked at without their tools: push.sh asks. On 2026-12-30 main held for an hour a Windows app that did not compile.
#   others.sh <a folder of its own; it is made anew>
# Windows: compiled whole up to the linker, to IR, for windows-x64. Android: every function is checked, for this system's target: its compiler wants
# Android's own tools even for IR. Neither is linked or run here; the tests are left out, for they are this system's. Two minutes on 4 cores.
# Wants both toolkits' commits in BLOOD_SRC (windows/ui_shell/workspace.sh and android/ui_shell/toolkit.sh name them): git fetch origin <commit>.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); mkdir -p "$1"; to=$(cd "$1" && pwd); rm -rf "$to/windows" "$to/android"
trap 'rm -rf "$to/windows" "$to/android"' EXIT
made() { "$root/$1/ui_shell/workspace.sh" "$to/$1" > "$to/$1.said" 2>&1 || { cat "$to/$1.said" >&2; echo "others: no workspace for $1" >&2; exit 1; }; rm -rf "$to/$1/app/tests"; }
made windows; made android
db=$("$here/db.sh" push-windows "$to/windows")
end=0
(cd "$to/windows" && env ${db:+BLOOD_DB="$db"} blood build app.main --target windows-x64 --emit ir -o "$to/windows/ir") > "$to/windows.said" 2>&1 || { grep -v '^warning' "$to/windows.said" | head -40 >&2; echo "others: the Windows app does not compile" >&2; end=1; }
(cd "$to/android" && blood check app) > "$to/android.said" 2>&1 || { grep -v '^warning' "$to/android.said" | head -40 >&2; echo "others: the Android app does not compile" >&2; end=1; }
[ $end = 1 ] || echo "others: Windows compiled to IR, Android checked; neither linked nor run"
exit $end
