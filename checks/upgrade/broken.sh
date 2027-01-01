#!/bin/sh
# broken.sh <work folder> <new folder> [name ...]: every mistake of broken.txt in a copy of the Blood core; the short runs must see it.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); w=$(cd "$1" && pwd); mkdir -p "$2"; o=$(cd "$2" && pwd); shift 2
"$root/mac/blood-ffi/build.sh" --is-fresh "$w/blood/core"   # setup.sh makes it anew
grep -v '^#' "$here/broken.txt" > "$o/list"
# judge <folder> <run ...>: do the runs end as they must? Of the 120 random schedules a few do not with any version (report.md): more than five do not pass.
judge() {
    d=$1; shift; said=""; good=1
    for r in "$@"; do
        if ! grep -aq 'compared,' "$d/$r"; then said="$said $r did not end"; good=0; continue; fi
        if [ "$r" = logs ]; then k=$(sed -nE 's/^([0-9]+) of [0-9]+ schedules did not end.*/\1/p' "$d/$r"); said="$said $r: ${k:-?} of 120 schedules"; [ "${k:-99}" -le 5 ] || good=0
        else k=$(grep -aoE '[0-9]+ wrong' "$d/$r" | tail -1); said="$said $r: $k"; [ "$k" = "0 wrong" ] || good=0; fi
    done
    [ $good = 1 ]
}
one() {   # one <name: why> <file> <edit> [kinds]
    n=${1%%:*}; d=$o/$n; mkdir -p "$d/jars" "$d/cores/blood"
    rm -f "$d/cores/blood/libblood.so"
    VB_ROOT=$root "$root/mac/blood-ffi/build.sh" --with "$root/android/core" --edit "$3" "$2" -o "$d/core" > "$d/log" 2>&1 &&
        "$root/android/bindings/build.sh" "$w/pin" "$d/core" "$d/cores/blood/libblood.so" >> "$d/log" 2>&1 || { echo "NOT BUILT $1: $(tail -1 "$d/log")"; untried=1; return; }
    for x in "$w"/jars/*; do ln -sfn "$x" "$d/jars/"; done; for x in "$w"/cores/*; do [ "$(basename "$x")" = blood ] || ln -sfn "$x" "$d/cores/"; done
    ln -sfn "$w/clock.so" "$d/clock.so"; ln -sfn "$w/pin" "$d/pin"
    export HEAP=1500m NO_PICTURE=1
    EDITED=1 timeout 300 "$here/run.sh" "$d" upgrade v26.9 1-3 25 > "$d/upgrade" 2>&1 || true
    EDITED=1 timeout 300 "$here/run.sh" "$d" logs v26.9,blood,v26.9 1-120 > "$d/logs" 2>&1 || true
    runs="upgrade logs"; [ "${4:-}" != kinds ] || { runs="$runs kinds"; timeout 300 env -u NO_PICTURE EDITED=1 "$here/run.sh" "$d" kinds v26.9,blood 1-1 > "$d/kinds" 2>&1 || true; }
    if judge "$d" $runs; then echo "MISSED  $1 ($said )"; else echo "caught  $1 ($said )"; fi
    rm -rf "$d/core"
}
# The same runs on the core as it is, first: they must find nothing, or no "caught" below means anything.
export HEAP=1500m NO_PICTURE=1
"$here/run.sh" "$w" upgrade v26.9 1-3 25 > "$o/upgrade" 2>&1 || true; "$here/run.sh" "$w" logs v26.9,blood,v26.9 1-120 > "$o/logs" 2>&1 || true
env -u NO_PICTURE "$here/run.sh" "$w" kinds v26.9,blood 1-1 > "$o/kinds" 2>&1 || true
judge "$o" upgrade logs kinds || { echo "the core as it is does not pass ($said )"; grep -a ^WRONG "$o/upgrade" "$o/logs" "$o/kinds" | head -5; exit 1; }
echo "as it is ($said )"; untried=
while IFS='|' read -r name file edit more; do
    [ $# -eq 0 ] || case " $* " in *" ${name%%:*} "*) ;; *) continue ;; esac
    one "$name" "$file" "$edit" "$more" < /dev/null
done < "$o/list"
# A mistake that could not be put in was not tried; one that is missed is for a person to judge (report.md).
[ -z "$untried" ]
