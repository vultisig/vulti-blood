#!/bin/sh
# Calls beside a thread that has the same object (threads.c), on both back ends, and the copies that must fail there.
#
#   mac/blood-ffi/threads.sh [folder of the libraries, target/mac-diff]
#
# Needs the case program, and <folder>/own and <folder>/clang as differential/run.sh leaves them.
# ROUNDS: how often each, 400 unless set.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=${VB_ROOT:-$(cd "$here/../.." && pwd)}
libs=${1:-$root/target/mac-diff} gen=${VB_CASES:-$root/target/mac-cases/release/vb-mac-cases}
"$here/build.sh" --is-fresh "$libs/own" "$libs/clang"
t=$root/target/mac-threads; mkdir -p "$t"; export ROUNDS=${ROUNDS:-400}
python3 "$here/residue_quick.py" > "$t/quick.in"
"$gen" 1 1 pairing | python3 "$here/residue_pairing.py" > "$t/pairing.in"
make() { cc -O2 -I"$1" "$here/threads.c" "$1/libvulti_blood.a" -o "$2" -lm -lpthread -ldl; }
run() { if [ "$2" = reconcile ]; then timeout 300 "$1" "$2"; else timeout 300 "$1" "$2" "$t/$2.in"; fi; }
bad=0
for v in own clang; do
    make "$libs/$v" "$t/$v"
    for p in reconcile quick pairing; do echo "== $p, $v"; run "$t/$v" $p || { echo FAILED; bad=1; }; done
done
n=0 caught=0 c=$(mktemp -d "${TMPDIR:-/tmp}/vb-threads.XXXXXX")/cache
while IFS='|' read -r p file edit; do
    case $p in \#*|"") continue ;; esac
    n=$((n + 1)); d=$t/broken; rm -rf "${d:?}" "${c:?}"; mkdir -p "$d" "$c"
    # A cache of its own for the copy: Blood keeps one for every folder it has seen. Outside the checkout: 0.0.27 refuses one inside.
    BLOOD_CACHE_DIR=$c "$here/build.sh" -o "$d" --edit "$edit" "$file" > "$d/log" 2>&1 || { echo "NOT BUILT $edit"; bad=1; continue; }
    make "$d" "$d/threads"
    if run "$d/threads" "$p" > "$d/out" 2>&1 < /dev/null; then echo "MISSED $p $edit"; else caught=$((caught + 1)); echo "caught $p, $(grep -c rounds "$d/out") rows: $(sed -n 's/.*, \([0-9]* wrong\)$/\1/p' "$d/out" | tr '\n' ' ')"; fi
done < "$here/broken/threads.txt"
rm -rf "${t:?}/broken" "$(dirname "$c")"
echo "$caught of $n caught"
[ $bad = 0 ] && [ $caught = $n ] && echo "as expected" || { echo "NOT as expected"; exit 1; }
