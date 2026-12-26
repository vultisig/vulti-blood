#!/bin/sh
# Three devices, as three programs at once, over a folder (app.link.Shelf): a vault made
# on three devices, or made on two that gets its third, or renamed; an unlock by any two after it.
#   trio.sh <vulti-ui> <new folder>
set -eu
app=$(cd "$(dirname "$1")" && pwd)/$(basename "$1"); here=$(cd "$(dirname "$0")" && pwd)
S=$here/scripts/trio; mkdir "$2" "$2/log"; cd "$2"
one() { VULTI_XFER=$PWD/$1 VULTI_LINK=$PWD/$1/link VULTI_NAME=$2 timeout 90 "$app" walk "$1/$3" "$S/$4.txt" > "log/$1-$4.txt" 2>&1 || true; }
# `three` makes it on three at once, `two` on two and adds the third.
run() {
    mkdir "$1" "$1/a" "$1/b" "$1/c"
    one "$1" "Mac A" a "$2A" & x=$!; one "$1" "Phone B" b "$2B" & y=$!; one "$1" "Phone C" c "$2C" & z=$!
    wait $x; wait $y; wait $z
}
run three made & m=$!
run two added & n=$!
run name renamed & o=$!
wait $m; wait $n; wait $o
echo "$(cat log/*.txt | grep -c '^ok  ') lines went well, $(cat log/*.txt | grep -c '^FAIL') did not:"
grep -H '^FAIL' log/*.txt | sed 's/^log\///' || true
echo "left on the shelf: $(ls three/link two/link name/link | grep -c '\.' || true) frames"
! grep -l 'blood trap' log/*.txt
