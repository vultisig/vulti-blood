#!/bin/sh
# What the machine code does with secrets, for a build of build.sh:
#   secrets.sh OUT     after build.sh OUT BACK_END. Needs clang or gcc, valgrind.
set -eu
here=$(cd "$(dirname "$0")" && pwd); out=$(cd "$1" && pwd)
gcc -O1 -g -o "$out/leak" "$here/secrets/leak.c" "$out/libvd_derp.a" -lm -lpthread -ldl
valgrind --num-callers=6 --error-limit=no "$out/leak" taint >"$out/taint.txt" 2>&1 || true
python3 -I "$here/secrets/taint.py" "$out/taint.txt" || r=1
for seed in 1 2 3; do
    "$out/vd-derp" needles "$out/needles" $seed
    echo "residue, inputs $seed"; "$out/leak" residue "$out/needles" || r=1
done
exit ${r:-0}
