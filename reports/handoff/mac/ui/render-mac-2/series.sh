#!/bin/bash
# series.sh <out> <limit s> <n> <cmd...>: n runs, machine state before and after each, hard limit
O=SCRATCH; cd $O
out=$1; lim=$2; n=$3; shift 3; st=$O/state.txt
state(){ echo "$(date +%T) $1 | $(uptime | sed 's/.*averages/load/') | locked=$(ioreg -n Root -d1 -a | grep -c CGSSessionScreenIsLocked) | $(pmset -g batt | head -1 | cut -d"'" -f2) $(pmset -g batt | grep -o '[0-9]*%') | idle=$(( $(ioreg -c IOHIDSystem -r -d1 -k HIDIdleTime | awk '/"HIDIdleTime"/{print $NF; exit}') / 1000000000 ))s | $(pmset -g therm | grep -i -E 'warning|limit' | tr '\n' ' ') | top: $(ps -Aro pcpu=,ucomm= | head -4 | tr -s ' ' | tr '\n' ',')" >> $st; }
for i in $n; do
  state "before $out run $i"
  "$@" >> $out 2>> $out.err & p=$!
  t=0; while kill -0 $p 2>/dev/null; do sleep 1; t=$((t+1)); [ $t -gt $lim ] && { echo "OVERRUN $out $i" >> $st; kill $p; }; done
  wait $p; echo "   rc $? after ${t}s" >> $st; state "after  $out run $i"; sleep 5
done
