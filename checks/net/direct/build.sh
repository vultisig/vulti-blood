#!/bin/sh
# The example as a program: build.sh OUT [libllvm|clang]. Needs blood 0.0.23, and upstream's `cbor` as libtailcat's build.sh does.
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; out=$(cd "$1" && pwd)
"$here/../tailcat/stage.sh" "$out/ws"
rm -rf "$out/ws/checks"; mkdir -p "$out/ws/checks/net/direct"; cp "$here"/*.blood "$out/ws/checks/net/direct/"
echo 'Workspace { members: ["blood/xchacha", "blood/mlkem", "blood/net/*", "checks/net/direct"] }' >"$out/ws/workspace.blood"
[ "${BLOOD_OFFLINE:-0}" = 1 ] || (cd "$out/ws" && blood pkg fetch)
cd "$out/ws" && BLOOD_CACHE_DIR=${BLOOD_CACHE_DIR:-$out/cache} BLOOD_RELEASE_CC=${2:-libllvm} blood --db "$out/db" build way.main.main --release -o "$out/way"
# That it links shows that it needs nothing of libtailcat's C side: tc.o is not there.
