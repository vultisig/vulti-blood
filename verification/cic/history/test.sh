#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$1" && pwd)
b=${BLOOD_NET:-"$HOME/Dev/Vulti/blood-out/upstream-0.0.23/blood"}
case "$("$b" --version)" in "blood 0.0.23 (#219fa5d2,"*|"blood 0.0.23 (#304e45c1,"*) ;; *) echo 'Expected Blood 0.0.23 #219fa5d2 or #304e45c1' >&2; exit 2;; esac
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
