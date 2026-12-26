#!/bin/sh
# Does the check of what a screen reader is told notice? Each line of a11y_broken.txt breaks one thing in a copy of the
# workspace, by a sed on one file; the test it names must then fail. Three copies at once.
#   a11y_broken.sh <folder made by workspace.sh> <folder for the copies> [only lines with this]
set -u
here=$(cd "$(dirname "$0")" && pwd); from=$(cd "$1" && pwd); mkdir -p "$2"; to=$(cd "$2" && pwd)
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
# Blood keeps some 90 MB for each workspace it has seen: ours lie beside the copies and go with them.
export BLOOD_CACHE_DIR="$to/cache"; trap 'rm -rf "$to/cache" "$to"/ws?' EXIT
grep -v '^#' "$here/a11y_broken.txt" | { [ $# -gt 2 ] && grep -- "$3" || cat; } > "$to/list"
one() {
    k=$1; ws=$to/ws$k; rm -rf "$ws"; mkdir -p "$ws"; (cd "$from" && tar -cf - --exclude ports --exclude .blood .) | tar -xf - -C "$ws"
    awk "NR % 3 == $k" "$to/list" | while IFS='~' read -r what file how test; do
        cp "$ws/$file" "$to/keep$k"; sed "$how" "$to/keep$k" > "$ws/$file"
        if cmp -s "$to/keep$k" "$ws/$file"; then echo "NOT BROKEN  $what"; continue; fi
        out=$(cd "$ws" && blood test app -k "$test" --skip-tag slow 2>&1 < /dev/null)
        if echo "$out" | grep -qE 'refused=[1-9]'; then echo "DOES NOT BUILD  $what"; echo "$out" | grep rejected | head -2
        elif echo "$out" | grep -qE 'failed=[1-9]'; then echo "caught  $what"
        else echo "MISSED  $what"; fi
        cp "$to/keep$k" "$ws/$file"
    done
}
one 0 > "$to/out0" & one 1 > "$to/out1" & one 2 > "$to/out2" & wait
cat "$to/out0" "$to/out1" "$to/out2"
! grep -vq '^caught' "$to/out0" "$to/out1" "$to/out2"
