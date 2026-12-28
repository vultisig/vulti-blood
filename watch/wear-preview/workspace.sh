#!/bin/sh
# Assemble a synthetic Activity and its native library sources. No SDK steps.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?empty scratch folder}
sh "$here/../view/workspace.sh" "$out"
ui=$out/pkg/ui
grep -q 'pub struct ViewBounds' "$ui/android/view.blood" || { echo "Toolkit lacks ViewBounds" >&2; exit 1; }
mkdir -p "$out/res/drawable"
cp "$here/../../android/ui_shell/res/drawable/symbol_lock_shield_fill.xml" "$out/res/drawable/"
host=$out/preview
mkdir -p "$host/android" "$host/mac" "$out/java"
cp "$here"/*.blood "$host/"
cp "$ui/ui_host_abi.h" "$ui/ui_host_abi_gen.h" "$ui/ui_clips.h" "$ui/ui_icons.h" "$host/"
cp "$ui/mac/ui_types.h" "$host/mac/"
cp "$ui/android/AndroidApp.h" "$host/android/"
cp -R "$ui/android/host" "$host/android/"
cp -R "$ui/android/java/." "$here/java/." "$out/java/"
cp "$here/AndroidManifest.xml" "$out/"
sed -i 's/"layout", "view"/"pkg\/ui\/android", "layout", "view", "preview"/' "$out/workspace.blood"
grep -q '"preview"' "$out/workspace.blood"
