#!/bin/sh
# A vault made on two devices, as two programs over a folder, and its emergency key as a picture: made on one, shown and checked on the other.
#   picture.sh <vulti-ui, a release build> <new folder>
# By hand: a key is really hidden and found, a quarter of a minute with a release build and minutes without.
set -eu
app=$(cd "$(dirname "$1")" && pwd)/$(basename "$1"); S=$(cd "$(dirname "$0")" && pwd)/scripts/picture
mkdir "$2" "$2/a" "$2/b" "$2/log"; cd "$2"
one() { VULTI_XFER=$PWD VULTI_LINK=$PWD/link VULTI_NAME=$2 timeout 240 "$app" walk "$1" "$S/$3.txt" > "log/$3.txt" 2>&1 || true; }
one a "Mac A" A & x=$!; one b "Phone B" B & y=$!; wait $x; wait $y
n=$(cat log/*.txt | grep -c '^ok  ' || true); want=$(cat "$S"/*.txt | grep -c .)
echo "$n of $want lines went well"
! grep -H '^FAIL\|blood trap' log/*.txt && [ "$n" = "$want" ]
