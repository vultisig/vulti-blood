#!/bin/sh
# build.sh OUTPUT-FOLDER       the Linux app and its two helpers, for any PC of 64 bits since about 2009 (x86-64-v2), checked to be so.
# Needs what workspace.sh needs. A cache of its own: one that was made for another processor must not be used.
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; out=$(cd "$1" && pwd)
export BLOOD_CPU=x86-64-v2 BLOOD_CACHE_DIR=$out/cache-v2
rm -rf "$out/ws"; sh "$here/workspace.sh" "$out/ws" > "$out/ws.log" 2>&1 || { tail -5 "$out/ws.log" >&2; exit 1; }
(cd "$out/ws" && blood build --release app.main -o "$out/vulti-blood") > "$out/app.log" 2>&1 || { grep -v '^$' "$out/app.log" | head -40 >&2; exit 1; }
sh "$here/helpers.sh" "$out/helpers"
sh "$here/old_pc.sh" "$out/vulti-blood" "$out/helpers/vulti-mcp" "$out/helpers/vulti-native-host"
