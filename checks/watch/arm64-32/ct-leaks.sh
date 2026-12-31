#!/bin/sh
# ct-leaks.sh <folder for the work> <qemu with plugins> <qemu-plugin.h's folder>: two copies of the core with a leak in the scalar multiplication; ct.sh has to report each.
set -u
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; w=$(cd "$1" && pwd); n=0
leak() { # name, sed script
    EDIT=$2 FILE=shares/p256_point.blood "$here/run.sh" "$w/$1" hold > "$w/$1.txt" 2>&1; [ -e "$w/$1/host" ] || { echo "NOT BUILT $1"; tail -3 "$w/$1.txt"; return; }
    "$here/ct.sh" "$w/$1" "$Q" "$I" > "$w/$1.ct" 2>&1 && echo "MISSED  $1" || { grep -q '^? .*\(p256\|cosign_unlock\|add_\|times\)' "$w/$1.ct" && { n=$((n + 1)); echo "caught  $1: $(grep -m1 '^? .*p256' "$w/$1.ct" | cut -c1-140)"; } || { echo "NOT for its leak $1"; tail -3 "$w/$1.ct"; }; }
}
Q=$2 I=$3
leak by-its-index 's/^        for j in 0\.\.8 {$/        for j in (if size == 0 { 0u64 } else { size - 1 })..(if size == 0 { 0u64 } else { size }) {/'
leak stops-early 's/^            let m = mask_of(std\.crypto\.ct_is_zero_u64((j + 1) ^ size))$/            if j > size { break }\n&/'
echo "$n of 2 caught"; [ $n = 2 ]
