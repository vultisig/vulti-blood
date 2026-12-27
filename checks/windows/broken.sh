#!/bin/bash
# broken.sh OUT PART:LINE...     deliberately broken copies of the core for windows-x64, one after another: line LINE of mac/blood-ffi/broken/PART.txt.
# Each must give wrong answers in the function that the line names. GEN, WIN: as core.sh.
set -u; here=$(cd "$(dirname "$0")" && pwd); ffi=$here/../../mac/blood-ffi; out=$1; shift; W=${WIN:-/opt/win}; missed=0; mkdir -p "$out"
for x in "$@"; do p=${x%:*} l=$(sed '/^#/d;/^$/d' "$ffi/broken/${x%:*}.txt" | sed -n "${x#*:}p"); fn=${l%%|*} r=${l#*|}; f=${r%%|*} e=${r#*|}
    if ! bash "$here/core.sh" build "$out" --edit "$e" "$f" > "$out/log" 2>&1; then echo "$x $fn NOT BUILT"; missed=1; continue; fi
    n=$("$GEN" 7 1 "$p" 2>/dev/null | "$W/wine.sh" "$out/test.exe" 2>/dev/null | tr -d '\r' | awk -v f="$fn" '$1==f{print $6+$7}')
    if [ "${n:-0}" -gt 0 ]; then echo "$x $fn caught: $n wrong"; else echo "$x $fn MISSED"; missed=1; fi; done; exit $missed
