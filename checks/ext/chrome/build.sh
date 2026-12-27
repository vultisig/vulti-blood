#!/bin/sh
# The programs that run.py works, into a new folder: chrome-app (the Blood app's side, chrome_app.blood) and the two helpers as they are in blood/helpers.
#   BLOOD_SRC=… BLOOD_STD_STORE=… build.sh <new folder> [script that breaks <folder>/ws/app ...]        about 90 s
#   PATCHES="a.patch b.patch": of blood/ui_app, from the repository's root, put in first (reports/ext/patches, until they are on main)
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(git -C "$here" rev-parse --show-toplevel); out=${1:?a new folder}; shift
[ ! -e "$out" ] || { echo "build: $out is there already" >&2; exit 1; }
mkdir -p "$out/bin" "$out/src"; out=$(cd "$out" && pwd)
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
"$root/blood/ui_app/workspace.sh" "$out/ws" > /dev/null
for p in ${PATCHES:-}; do patch -s -d "$out/ws/app" -p3 < "$p"; done
clang -O2 -Wall -Wextra "$here/recorder.c" -o "$out/recorder"
python3 -I "$here/aside.py" "$out/ws"
cp "$here/chrome_app.blood" "$out/ws/app/"
for p in "$@"; do sh "$p" "$out/ws/app"; done
cp -R "$root/blood/helpers/relay" "$root/blood/helpers/mcp" "$root/blood/helpers/native_host" "$out/src/"
echo 'Workspace { members: ["relay", "mcp", "native_host"] }' > "$out/src/workspace.blood"
(cd "$out/src" && blood build native_host.main --release --opt z -o "$out/bin/vulti-native-host" && blood build mcp.main --release --opt z -o "$out/bin/vulti-mcp") > "$out/helpers.log" 2>&1 & h=$!
(cd "$out/ws" && blood build app.chrome_app.main --release -o "$out/chrome-app") > "$out/app.log" 2>&1 || { cat "$out/app.log" >&2; exit 1; }
wait $h || { cat "$out/helpers.log" >&2; exit 1; }
