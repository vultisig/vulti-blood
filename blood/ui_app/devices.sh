#!/bin/sh
# Two and three devices, as programs of their own (pair.sh, trio.sh), over one vault made for it: the part of the walks that push.sh runs.
#   devices.sh <vulti-ui> <new folder>
# About 40 seconds, half of it one key hidden in a picture. Fails if a line does, or if fewer lines ran than there are.
set -eu
app=$(cd "$(dirname "$1")" && pwd)/$(basename "$1"); here=$(cd "$(dirname "$0")" && pwd)
mkdir "$2" "$2/base"; to=$(cd "$2" && pwd)
"$here/trio.sh" "$app" "$to/trio" > "$to/trio.txt" 2>&1 & three=$!
"$app" plain "$to/base/42-totp.png"
(cd "$to" && "$app" walk base "$here/../../reports/handoff/mac/first-build-probe-3/scripts/create.txt" > create.txt 2>&1) || true
! grep '^FAIL' "$to/create.txt" || exit 1
"$here/pair.sh" "$app" "$to" "$to/pair" > "$to/pair.txt" 2>&1 || true
wait $three || true
cat "$to/pair.txt" "$to/trio.txt"
grep -q '^185 lines went well, 0 did not' "$to/pair.txt" && grep -q '^169 lines went well, 0 did not' "$to/trio.txt" || { echo "devices: a line of two or three devices fails, or was not reached" >&2; exit 1; }
