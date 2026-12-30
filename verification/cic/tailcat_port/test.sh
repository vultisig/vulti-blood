#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$1" && pwd)
b=${BLOOD_NET:-"$HOME/Dev/Vulti/blood-out/upstream-0.0.23/blood"}
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
cd "$out"
mkdir filter replay
python3 -B "$here/stage.py" "$root" "$out"
printf 'module oracle\n\ngo 1.21\n' >go.mod
cp "$here/oracle.go" .
go version
GOWORK=off GOPROXY=off go run . >expected
echo 'Workspace { members: ["filter"] }' >workspace.blood
echo 'Package { name: "wireguard" }' >filter/package.blood
cat "$here/compare.blood" expected >filter/compare_tests.blood
"$b" --version
BLOOD_NO_VERDICT_CACHE=1 "$b" test filter/compare_tests.blood >result 2>&1 || { head -c 1000 result; exit 1; }
cat result
grep -q 'picked=1 executed=1 passed=1 failed=0 skipped=0 refused=0' result
