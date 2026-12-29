#!/bin/sh
# Offline. Use the same BLOOD_SRC, UI_REV and UI_TREE as workspace.sh.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
ws=${1:?the folder made by android/ui_shell/workspace.sh}
. "$here/../toolkit.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
stage_android_java "$tmp"
diff -qr "$ws/$android_java" "$tmp/$android_java"

# workspace.sh copies these inputs into app, where the native build reads
# them. A current Java tree alone cannot rule out a stale host or ABI.
set -- android/host android/AndroidApp.h mac/ui_types.h ui_host_abi.h ui_host_abi_gen.h ui_clips.h ui_icons.h
native=$BLOOD_SRC/pkg/ui
if [ -z "${UI_TREE:-}" ]; then
    native=$tmp/native
    mkdir "$native"
    git -C "$BLOOD_SRC" archive "$UI_REV:pkg/ui" "$@" | tar -xf - -C "$native"
fi
for path do
    diff -qr "$ws/app/$path" "$native/$path"
done
echo "Android Java and native host sources match the selected toolkit ($UI_REV)"
