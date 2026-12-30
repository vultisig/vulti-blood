#!/bin/sh
# fast.sh <a workspace of its own; it is made anew>      after checks/ci/tools.sh and `. $VT/env.sh`
# The part of blood/ui_app/push.sh that one compiler does, on the sources as they are checked out, with no git in it: the three checks of the texts,
# the workspace, the program, two and three devices with the onlooker, and the fast tests. For a machine of GitHub's on every push
# (.github/workflows/gate.yml), so that a red main is seen whoever pushed. It is NOT the gate: push.sh also compiles the Mac's part and AutoFill's
# library, asks the next compiler and builds the walks; those and slow.sh run there by night.
# Exit 1 with the first part that fails; the cheap parts first.
set -eu
here=$(cd "$(dirname "$0")" && pwd); app=$here/../../blood/ui_app; ws=${1:?the workspace}
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
t0=$(date +%s); said() { echo "fast: $1 ($(( $(date +%s) - t0 )) s since the start)"; }
echo "fast: $(blood --version), SHA-256 $(sha256sum < "$(command -v blood)" | cut -c1-16), at $(git -C "$here" rev-parse --short HEAD)"
python3 "$app/names.py"; python3 "$app/disks.py"; python3 "$app/symbols.py"
rm -rf "$ws" "$ws.devices"; "$app/workspace.sh" "$ws" > /dev/null; said "the workspace"
db=$("$app/db.sh" push-app "$ws"); [ -z "$db" ] || export BLOOD_DB=$db
(cd "$ws" && blood build app.main -o "$ws/built"); said "the program"
out=$(mktemp); trap 'rm -f "$out"' EXIT
{ "$app/devices.sh" "$ws/built" "$ws.devices" && python3 "$app/../ui_secure/app/onlooker.py" "$ws/built" "$ws.devices" one; } > "$out" 2>&1 & walks=$!
bad=0
(cd "$ws" && blood test app --skip-tag slow --slowest 6 < /dev/null) || { echo "fast: NOT ALL GREEN" >&2; bad=1; }; said "the fast tests"
wait $walks || { tail -30 "$out" >&2; echo "fast: two or three devices fail (devices.sh), or the disk tells the vault from its decoy (onlooker.py)" >&2; bad=1; }
tail -2 "$out"; said "two and three devices, the onlooker"
exit $bad
