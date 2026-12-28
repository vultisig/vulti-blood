#!/bin/sh
# Offline. Use the same BLOOD_SRC, UI_REV and UI_TREE as workspace.sh.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
ws=${1:?the folder made by android/ui_shell/workspace.sh}
. "$here/../toolkit.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
stage_android_java "$tmp"
diff -r "$ws/$android_java" "$tmp/$android_java"
echo "Android View sources match the assembled toolkit ($UI_REV)"
