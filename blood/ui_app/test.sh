#!/bin/sh
# The app's windowless tests, in two parts at once: those that hide a key in a
# picture (tag `slow`) with --release, since their arithmetic takes over a minute
# without, and the others as they are.
#   test.sh <folder made by workspace.sh>
set -u
cd "${1:?the workspace}"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
slowly=$(mktemp); trap 'rm -f "$slowly"' EXIT
blood test app --tag slow --release --show-output > "$slowly" 2>&1 & pid=$!
blood test app --skip-tag slow --show-output > "$slowly.fast" 2>&1; a=$?
wait $pid; b=$?
grep -hv '^$' "$slowly.fast" "$slowly"
rm -f "$slowly.fast"
[ $a = 0 ] && [ $b = 0 ]
