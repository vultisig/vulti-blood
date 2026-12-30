#!/bin/sh
# build.sh OUTPUT-FOLDER       the Linux app and its two helpers, for any PC of 64 bits since about 2009 (x86-64-v2), checked to be so.
# Needs what workspace.sh needs. A cache of its own: one that was made for another processor must not be used.
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; out=$(cd "$1" && pwd)
# A build output under the checkout cannot also hold the .25 cache.
# Resolve an external cache before either the app or helpers change directory.
if [ -n "${BLOOD_CACHE_DIR:-}" ]; then
    BLOOD_CACHE_DIR=$(realpath -m "$BLOOD_CACHE_DIR")/linux-x86-64-v2
else
    BLOOD_CACHE_DIR=$out/cache-v2
fi
export BLOOD_CPU=x86-64-v2 BLOOD_CACHE_DIR
rm -rf "$out/ws"; sh "$here/workspace.sh" "$out/ws" > "$out/ws.log" 2>&1 || { tail -5 "$out/ws.log" >&2; exit 1; }
# Where a header of the desktop is missing the toolkit builds a program that opens no window, and says nothing: told that they are there, it stops at the missing one.
sed -i '/linux: Link {/,/libs:/s/c_flags: \["-std=c23", /&"-DUI_LINUX_HAS_SHELL=1", "-DUI_LINUX_HAS_WGPU=1", "-DUI_LINUX_HAS_TEXT=1", "-DUI_LINUX_HAS_ATSPI=1", "-DUI_LINUX_HAS_XRANDR=1", /' "$out/ws/pkg/ui/package.blood"
grep -q 'DUI_LINUX_HAS_SHELL=1' "$out/ws/pkg/ui/package.blood" || { echo "build: pkg/ui/package.blood is not as expected" >&2; exit 1; }
(cd "$out/ws" && blood build --release app.main -o "$out/vulti-blood") > "$out/app.log" 2>&1 || { grep -v '^$' "$out/app.log" | head -40 >&2; exit 1; }
sh "$here/helpers.sh" "$out/helpers"
sh "$here/old_pc.sh" "$out/vulti-blood" "$out/helpers/vulti-mcp" "$out/helpers/vulti-native-host"
