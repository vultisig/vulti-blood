#!/bin/zsh
# search.sh NAME SCRIPT : one run of the Swift test build, searched open, 2 s and 25 s after Lock. Counts only.
set -u
export LEFT_WHERE=1 LC_ALL=en_US.UTF-8; W=SCRATCH/mac3/e33/sw; L=SCRATCH/mac3/e33/left; B="$W/bin/Vulti Blood.app/Contents/MacOS/Vulti Blood"; X=$W/xfer
rm -f $X/open $X/open.done $X/locked; $W/run.sh $1 $2 150 & r=$!
pid_of() { pgrep -f "^$B" | head -1; }
for i in $(seq 600); do [ -e $X/open ] && break; kill -0 $r 2>/dev/null || break; sleep 0.1; done
[ -e $X/open ] || { echo "did not get there"; exit 1; }
p=$(pid_of); s() { echo "-- $1"; $L/left2 $p "$B" < $L/texts; }
s open; touch $X/open.done
for i in $(seq 200); do [ -e $X/locked ] && break; sleep 0.05; done; sleep 2; s "2 s after Lock"; sleep 20; s "25 s after Lock"
kill $p; wait $r; grep -E 'FAIL|STOPPED' $W/runs/$1.log | cut -c1-200
