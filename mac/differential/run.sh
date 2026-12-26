#!/bin/sh
# The Mac slice against vulti-ffi, on Linux.
#
#   mac/differential/run.sh [scale]      two seeds; scale 1 (default): 261,219 cases each; 4: 1,038,837
#
# 1. The library as it is: only parse_otpauth, password_health and
#    change_password_url may differ, for the three reasons in reports/mac/first-pass.md.
# 2. With mac/blood-ffi/offers applied to a scratch copy of the ports, on
#    Blood's own back end and on clang: nothing may differ.
# 3. Each broken copy of blood-ffi/broken.txt: its function must differ.
# Needs the Rust side built: cargo build --release --locked in this folder, with
# CARGO_TARGET_DIR=<repo>/target/mac-cases.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); ffi=$root/mac/blood-ffi
scale=${1:-1} t=$root/target/mac-diff gen=$root/target/mac-cases/release/vb-mac-cases
mkdir -p "$t"
offers="--patch $ffi/offers/steam-link.patch --patch $ffi/offers/health-duration.patch --patch $ffi/offers/host-number.patch"
make() {   # make <folder> <build arguments ...>
    d=$1; shift; mkdir -p "$d"
    "$ffi/build.sh" "$@" -o "$d" > "$d/log" 2>&1 || { echo "BUILD FAILED $d"; tail -5 "$d/log"; return 1; }
    cc -O2 -Wall -Wextra -I"$d" "$ffi/test.c" "$d/libvulti_blood.a" -o "$d/test" -lm -lpthread -ldl
}
make "$t/asis" & make "$t/offers" $offers & make "$t/clang" $offers --clang & 
"$gen" 7 1 > "$t/cases7" & wait
for d in asis offers clang; do echo "$d: $(tail -1 "$t/$d/log")"; done
! cmp -s "$t/offers/libvulti_blood.a" "$t/clang/libvulti_blood.a" || { echo "the two back ends gave one file"; exit 1; }
bad=0
for d in asis offers clang; do for seed in 1 2; do
    ("$gen" $seed "$scale" | "$t/$d/test" > "$t/$d/out$seed" || true) &
done; wait; done
for d in asis offers clang; do for seed in 1 2; do
    echo; echo "== $d, seed $seed"; cat "$t/$d/out$seed"
    case $d in
    asis) awk '$1 !~ /^(parse_otpauth|password_health|change_password_url)$/ && $6 ~ /^[1-9][0-9]*$/ { exit 1 }' "$t/$d/out$seed" || bad=1 ;;
    *) grep -q '^[0-9]* cases, 0 wrong$' "$t/$d/out$seed" || bad=1 ;;
    esac
done; done
echo; echo "== broken copies"
n=0
while IFS='|' read -r fn file edit; do
    case $fn in \#*|"") continue ;; esac
    n=$((n + 1)); d=$t/broken$n
    (make "$d" $offers --edit "$edit" "$file" && { "$d/test" < "$t/cases7" > "$d/out" || true
        w=$(awk -v f="$fn" '$1 == f { print $6 }' "$d/out"); others=$(awk -v f="$fn" '$6 ~ /^[1-9][0-9]*$/ && $1 != f { printf " %s:%s", $1, $6 }' "$d/out")
        [ "${w:-0}" -gt 0 ] && echo "caught  $fn: $w wrong (others:${others:- none})  $file" || echo "MISSED  $fn  $file"; } > "$d/said" 2>&1) &
    [ $((n % 4)) -ne 0 ] || wait
done < "$ffi/broken.txt"
wait
for i in $(seq 1 $n); do cat "$t/broken$i/said" 2>/dev/null || { echo "NOT BUILT $i"; bad=1; }; done
! cat "$t"/broken*/said | grep -q MISSED || bad=1
[ $bad = 0 ] && echo "as expected" || { echo "NOT as expected"; exit 1; }
