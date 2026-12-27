#!/bin/sh
# What Blood's own graphics memory while drawing is made of: parts.sh <blood checkout> <folder with sysprobe from build.sh>
# On a Mac, some 3 minutes; windows come and go. Stops only the processes it started. Leave the Mac alone meanwhile.
set -eu
src=$(cd "${1:?blood checkout}" && pwd); out=$(cd "${2:?folder with sysprobe}" && pwd); here=$(cd "$(dirname "$0")" && pwd)
lib=$src/pkg/ui/mac/shaders.metallib
xcrun clang -fobjc-arc -O2 -Wall "$here/parts.m" -framework Cocoa -framework Metal -framework QuartzCore -o "$out/parts"
xcrun clang -fobjc-arc -O2 -Wall "$here/bare.m" -framework Cocoa -framework Metal -framework QuartzCore -o "$out/bare"
echo "== one after another, the copy pass first"; "$out/parts" "$lib" ladder first=copy
echo "== one after another, the pipelines first"; "$out/parts" "$lib" ladder first=pipelines
echo "== the glyph upload"; "$out/parts" "$lib" upload
for d in nothing pipelines queue; do echo "== let go: $d"; "$out/parts" "$lib" letgo=$d; done
sizes() { # name, pid: how large the driver's blocks are, and how many of each
  echo "== blocks of owned unmapped (graphics): $1"
  vmmap "$2" 2>/dev/null | grep 'owned unmapped (graphics)' | grep -oE '\[ *[0-9.]+[KMG]' | tr -d '[ ' | sort | uniq -c | sort -k2 -h || true; }
echo "== Blood's own window, what it makes and when"
"$out/sysprobe" window trace=1 > "$out/trace.txt" 2>&1 & pid=$!
sleep 5; sizes blood $pid > "$out/blocks.txt"; sleep 9; kill $pid 2>/dev/null || true; wait $pid 2>/dev/null || true; cat "$out/trace.txt"
"$out/bare" metal > /dev/null 2>&1 & pid=$!
sleep 5; sizes "a bare window" $pid >> "$out/blocks.txt"; kill $pid 2>/dev/null || true; wait $pid 2>/dev/null || true; cat "$out/blocks.txt"
