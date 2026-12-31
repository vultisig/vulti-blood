#!/bin/sh
# The harness of blood/net/road as a program: build.sh OUT [libllvm|clang]. As ../direct/build.sh.
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; out=$(cd "$1" && pwd)
"$here/../tailcat/stage.sh" "$out/ws"
rm -rf "$out/ws/checks"; mkdir -p "$out/ws/checks/net/road"; cp "$here"/*.blood "$out/ws/checks/net/road/"
sed -i.was 's#"blood/net/\*"#"blood/net/*", "checks/net/road"#' "$out/ws/workspace.blood"; rm "$out/ws/workspace.blood.was"
[ "${BLOOD_OFFLINE:-0}" = 1 ] || (cd "$out/ws" && blood pkg fetch)
cd "$out/ws" && BLOOD_CACHE_DIR=${BLOOD_CACHE_DIR:-$out/cache} BLOOD_RELEASE_CC=${2:-libllvm} blood --db "$out/db" build road_check.main.main --release ${ROAD_SYMBOLS:+--symbols} -o "$out/road"
