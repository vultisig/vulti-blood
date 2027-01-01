#!/bin/sh
# The Mac app's Blood library against vulti-ffi, on Linux.
#
#   mac/differential/run.sh [scale] [part ...]     two seeds each; no part: all
#
# 1. The library, on Blood's own back end and on clang: nothing may differ.
# 2. Each broken copy of blood-ffi/broken/<part>.txt: its function must differ.
# Needs the Rust side built: cargo build --release --locked in this folder, with
# CARGO_TARGET_DIR=<repo>/target/mac-cases.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); ffi=$root/mac/blood-ffi
scale=${1:-1}; [ $# -eq 0 ] || shift
[ $# -gt 0 ] || set -- $(cd "$ffi/broken" && ls *.txt | sed 's/\.txt$//' | grep -v '^threads$')
t=$root/target/mac-diff jobs=${JOBS:-4}
# All of it on a copy: what is edited while this runs is not in it.
rm -rf "${t:?}/copy"; mkdir -p "$t/copy"
cp -r "$ffi" "$t/copy/blood-ffi"; cp "$root/target/mac-cases/release/vb-mac-cases" "$t/copy/"
export VB_ROOT="$root" VB_REV=$(git -C "$root" rev-parse HEAD); ffi=$t/copy/blood-ffi gen=$t/copy/vb-mac-cases
make() {   # make <folder> <build arguments ...>
    d=$1; shift; mkdir -p "$d"
    for w in "$ffi"/for-tests/*/; do [ ! -d "$w" ] || set -- "$@" --with "$w"; done   # exports that only the cases call
    "$ffi/build.sh" "$@" -o "$d" > "$d/log" 2>&1 || { echo "BUILD FAILED $d"; tail -5 "$d/log"; return 1; }
    cc -O2 -Wall -Wextra -I"$d" "$ffi/test.c" "$d/libvulti_blood.a" -o "$d/test" -lm -lpthread -ldl
}
rm -f "$t"/own/libvulti_blood.a "$t"/own/test "$t"/clang/libvulti_blood.a "$t"/clang/test   # a build that fails must not leave the last one to be compared
make "$t/own" & make "$t/clang" --clang & wait
"$ffi/build.sh" --is-fresh "$t/own" "$t/clang" && [ -x "$t/own/test" ] && [ -x "$t/clang/test" ] || { echo "NOT as expected: a library was not built"; exit 1; }
for d in own clang; do echo "$d: $(tail -1 "$t/$d/log")"; done
! cmp -s "$t/own/libvulti_blood.a" "$t/clang/libvulti_blood.a" || { echo "the two back ends gave one file"; exit 1; }
bad=0 n=0
for part in "$@"; do for seed in 1 2; do
    ("$gen" $seed "$scale" "$part" > "$t/$part$seed.cases" || rm -f "$t/$part$seed.cases"
    for d in own clang; do "$t/$d/test" < "$t/$part$seed.cases" > "$t/$d/$part$seed" 2>&1 || echo "FAILED" >> "$t/$d/$part$seed"; done
    rm -f "$t/$part$seed.cases") &
    n=$((n + 1)); [ $((n % jobs)) -ne 0 ] || wait
done; done; wait
for part in "$@"; do for d in own clang; do for seed in 1 2; do
    echo; echo "== $part, $d, seed $seed"; cat "$t/$d/$part$seed"
    ! grep -q FAILED "$t/$d/$part$seed" || bad=1
done; done; done
echo; echo "== broken copies"
n=0
for part in "$@"; do
    "$gen" 7 1 "$part" > "$t/$part.cases"
    while IFS='|' read -r fn file edit; do
        case $fn in \#*|"") continue ;; esac
        n=$((n + 1)); d=$t/broken$n; rm -f "${t:?}/broken$n/said"
        (make "$d" --edit "$edit" "$file" && { "$d/test" < "$t/$part.cases" > "$d/out" 2>&1 || true
            w=$(awk -v f="$fn" '$1 == f { print $6 + $7 }' "$d/out"); others=$(awk -v f="$fn" 'NF == 7 && $1 != f && $6 + $7 > 0 { printf " %s:%s", $1, $6 + $7 }' "$d/out")
            [ "${w:-0}" -gt 0 ] && echo "caught  $fn: $w wrong (others:${others:- none})  $file" || echo "MISSED  $fn  $file"; } > "$d/said" 2>&1) &
        [ $((n % jobs)) -ne 0 ] || wait
    done < "$ffi/broken/$part.txt"
    wait
done
for i in $(seq 1 $n); do cat "$t/broken$i/said" 2>/dev/null || { echo "NOT BUILT $i"; bad=1; }; done > "$t/broken.said"
cat "$t/broken.said"; caught=$(grep -c '^caught' "$t/broken.said" || true); echo "$caught of $n caught"
[ "$caught" = "$n" ] || bad=1
! grep -qE "MISSED|NOT BUILT|FAILED" "$t/broken.said" || bad=1
[ $bad = 0 ] && echo "as expected" || { echo "NOT as expected"; exit 1; }
