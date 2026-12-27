#!/bin/sh
# The app's windowless tests: the fast ones, then those that hide a key in a picture or hold very large values (slow.sh).
#   test.sh <folder made by workspace.sh>
set -u
here=$(cd "$(dirname "$0")" && pwd)
cd "${1:?the workspace}"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
bad=0
blood test app --skip-tag slow --show-output < /dev/null || bad=1
VB_MADE=1 sh "$here/slow.sh" "$PWD" || bad=1
exit $bad
