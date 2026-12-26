#!/bin/sh
# The app's windowless tests. Those that hide a key in a picture, or hold very large values (tag `slow`), run with
# --release and one after another: each uses every core by itself, and beside another it runs over its 90 seconds.
#   test.sh <folder made by workspace.sh>
set -u
cd "${1:?the workspace}"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
bad=0
blood test app --skip-tag slow --show-output < /dev/null || bad=1
names=$(blood test app --tag slow --list < /dev/null | grep '^app\.' | sed 's/ (.*//')
[ -n "$names" ] || { echo "test: no slow test was found" >&2; exit 1; }
echo "$names" | { while IFS= read -r one; do blood test "$one" --release --show-output < /dev/null || exit 1; done; } || bad=1
exit $bad
