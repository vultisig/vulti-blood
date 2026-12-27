#!/bin/zsh
# swift.sh NAME : the experiment's Swift build (own bundle id, test vault, sandbox); one event for the whole text into the password field of a new login, then Cancel and Lock. Counts only.
set -u; L=${0:A:h}; W=$L/sw; X=$W/xfer; B="SCRATCH/mac3/e33/sw/bin/Vulti Blood.app/Contents/MacOS/Vulti Blood"
export LEFT_WHERE=1 LC_ALL=en_US.UTF-8
rm -f $X/focused $X/open.done $X/locked; $W/run.sh $1 $W/scripts/posted.txt 150 & r=$!
for i in $(seq 600); do [ -e $X/focused ] && break; kill -0 $r 2>/dev/null || break; sleep 0.1; done
[ -e $X/focused ] || { echo "did not get there"; tail -5 $W/runs/$1.log | cut -c1-200; exit 1; }
p=$(pgrep -f "^$B" | head -1); s() { echo "-- $1"; $L/left2 $p "$B" < $L/texts-pw; }
s "before anything is posted"; cut -f2- $L/texts-pw | tr -d '\n' | $L/post $p all; sleep 0.6; s held; touch $X/open.done
for i in $(seq 200); do [ -e $X/locked ] && break; sleep 0.05; done; [ -e $X/locked ] || echo "NOT LOCKED"; sleep 2; s "2 s after Lock"; sleep 21; s "25 s after Lock"
kill $p; wait $r; grep -E 'FAIL|STOPPED| no ' $W/runs/$1.log | cut -c1-200
