#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$1" && pwd)
b=${BLOOD_NET:-"$HOME/Dev/Vulti/blood-out/upstream-0.0.23/blood"}
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
cd "$out"
mkdir -p apps/vproof
echo 'Workspace { members: ["apps/vproof"] }' >workspace.blood
echo 'Package { name: "vproof" }' >apps/vproof/package.blood
cp "$here/wire_tests.blood" apps/vproof/
python3 "$here/stage.py" "$root" "$out"
"$b" --version
BLOOD_NO_VERDICT_CACHE=1 "$b" test apps/vproof/wire_tests.blood >result 2>&1 || { cat result; exit 1; }
cat result
grep -q 'picked=1 executed=1 passed=1 failed=0 skipped=0 refused=0' result
