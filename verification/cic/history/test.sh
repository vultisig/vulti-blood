#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../../env.sh"
root=$(cd "$1" && pwd)
vt_net
b=$BLOOD_NET
export BLOOD_NO_VERDICT_CACHE=1
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
cd "$out"
cp -R "$root/blood/pairing" .
cp "$here/exhaustion_tests.blood" pairing/
echo 'Workspace { members: ["pairing"] }' >workspace.blood
"$b" --version
"$b" test pairing/exhaustion_tests.blood >test.log 2>&1 || { cat test.log; exit 1; }
cat test.log
grep -q '^ok listed=0 picked=2 executed=2 passed=2 failed=0 skipped=0 refused=0$' test.log
