#!/bin/sh
# Two devices, as two programs at once, by the Mac agent's scripts, with one press more:
# Add device (addA, addB), an unlock by the other device with changes on both
# sides (unlockA, unlockB). They talk by a folder (app.link.Shelf).
#   pair.sh <vulti-ui> <folder walk.sh made its base in> <new folder>
set -eu
app=$(cd "$(dirname "$1")" && pwd)/$(basename "$1"); here=$(cd "$(dirname "$0")" && pwd)
R=$here/../../reports/handoff/mac/first-build-probe-3/scripts
base=$(cd "$2/base" && pwd); mkdir "$3" "$3/log"; cd "$3"
cp -R "$base" a; mkdir b
export VULTI_XFER=$PWD/a VULTI_LINK=$PWD/link
sed '/^compare/q' "$R/login.txt" > first.txt
one() { VULTI_NAME=$1 timeout 90 "$app" walk "$2" "$3" > "log/$(basename "$3" .txt).txt" 2>&1 || true; }
one "Mac A" a first.txt
# The Mac agent's vault had two logins when its second device came.
one "Mac A" a "$here/scripts/second.txt"
both() { one "Mac A" a "$1" & one "Mac B" b "$2" & wait; }
# Since then "Add device" asks first: a device or a watch.
awk '{ print } $0 == "press\tAdd device" { print "press\tDevice. " }' "$R/addA.txt" > addA.txt
both addA.txt "$R/addB.txt"
both "$here/scripts/keepA.txt" "$here/scripts/keepB.txt"
both "$R/unlockA.txt" "$R/unlockB.txt"
one "Mac A" a "$here/scripts/old-key.txt"
echo "$(cat log/*.txt | grep -c '^ok  ') lines went well, $(cat log/*.txt | grep -c '^FAIL') did not:"
grep -H '^FAIL' log/*.txt | sed 's/^log\///' || true
echo "left on the shelf: $(ls link | wc -l) frames"
! grep -l 'blood trap' log/*.txt
