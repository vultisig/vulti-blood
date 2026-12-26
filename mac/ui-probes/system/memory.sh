#!/bin/sh
# What a window costs in memory, each case in a process of its own, and which part of it is Blood's.
#   memory.sh <folder with sysprobe from build.sh> [rounds, default 1] [case]     on a Mac; about 13 s a case
# Every process redraws for its first 7 s, then stands still. Read at 5 s ("drawing") and at 12 s ("still").
# Stops only the processes it started. MB throughout; the last three columns are vmmap's own names, dirty size.
set -eu
out=$(cd "${1:?folder with sysprobe}" && pwd); rounds=${2:-1}; only=${3:-}; here=$(cd "$(dirname "$0")" && pwd)
xcrun clang -fobjc-arc -O2 -Wall "$here/bare.m" -framework Cocoa -framework Metal -framework QuartzCore -o "$out/bare"
xcrun swiftc -O -parse-as-library "$here/swiftui.swift" -o "$out/swiftui"
read_one() { # case, moment, pid
  vmmap -summary "$3" 2>/dev/null > "$out/vmmap.txt" || { echo "$1 $2: gone"; return; }
  awk -v c="$1" -v m="$2" '
    function mb(s) { return s ~ /G$/ ? s * 1024 : s ~ /K$/ ? s / 1024 : s ~ /M$/ ? s + 0 : s / 1048576 }
    /^Physical footprint:/ { foot = mb($3) } /^Physical footprint \(peak\):/ { peak = mb($4) }
    # name (may hold spaces), then VIRTUAL RESIDENT DIRTY ...
    /^owned unmapped \(graphics\)/ { g = mb($6) } /^IOSurface/ { i = mb($4) } /^IOAccelerator/ { a += mb($(NF > 9 ? 5 : 4)) }
    END { printf "%-30s %-8s %8.1f %8.1f %10.1f %10.1f %10.1f\n", c, m, foot, peak, g, i, a }' "$out/vmmap.txt"; }
run() { # case, command...
  name=$1; shift; [ -z "$only" ] || [ "$only" = "$name" ] || return 0
  "$@" > "$out/last.log" 2>&1 & pid=$!
  sleep 5; read_one "$name" drawing $pid; cp "$out/vmmap.txt" "$out/vmmap-$name.txt"
  sleep 7; read_one "$name" still $pid
  kill $pid 2>/dev/null || true; wait $pid 2>/dev/null || true; }
printf '%-30s %-8s %8s %8s %10s %10s %10s\n' case moment footprint peak graphics IOSurface IOAccel
n=0; while [ $n -lt "$rounds" ]; do n=$((n + 1)); echo "round $n"
  run bare-appkit          "$out/bare" appkit
  run bare-swiftui         "$out/swiftui"
  run bare-metal           "$out/bare" metal
  run bare-metal-draw      "$out/bare" metal-draw
  run blood                "$out/sysprobe" window
  run blood-never-ticks    "$out/sysprobe" window tick=0
  run blood-large          "$out/sysprobe" window size=1400x900
  run blood-2-drawables    "$out/sysprobe" window drawables=2
  run blood-opaque-layer   "$out/sysprobe" window opaque=1
  run blood-no-backdrop    "$out/sysprobe" window backdrop=0
done
echo "whole summaries while drawing: $out/vmmap-<case>.txt"
