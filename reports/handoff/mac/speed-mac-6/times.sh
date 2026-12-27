#!/bin/zsh
# three undisturbed runs of each: new = the branch's library, whole table; old = its parent on main (the program of speed-mac-5), rows of 10,000.
# Undisturbed: load under 4 before, under 5 after, nobody at the Mac from two minutes before to the end. A disturbed run is kept apart and repeated.
E=SCRATCH/mac3/e87; cd $E
N=target/release/examples/speed; O=../e81/target/release/examples/speed; k=0
idle(){ ioreg -c IOHIDSystem -d 4 | awk '/"HIDIdleTime"/{printf "%d", $NF/1e9; exit}'; }
# Until 21:20 a run waits for two idle minutes; after that for the load alone, and says so.
gt(){ while :; do i=$(idle); l=$(sysctl -n vm.loadavg | awk '{print $2}'); late=0; [ $(date +%H%M) -ge 2120 ] && late=1
 [ $((l<4)) = 1 ] && { [ $i -ge 120 ] || [ $late = 1 ]; } && { echo "gate: idle $i s, $(uptime)$([ $i -lt 120 ] && echo ', THE MAC IN USE')"; return; }; sleep 5; done; }
run(){ local n=$1 o t l; shift; o=logs/$n.txt; [ -f $o ] && return; gt > $o; t=$SECONDS; "$@" >> $o 2>&1; echo "after: $(uptime)" >> $o; i=$(idle); echo "idle after: $i of $((SECONDS-t)) s" >> $o
 l=$(sysctl -n vm.loadavg | awk '{print $2}'); { { [ $i -gt $((SECONDS-t)) ] || grep -q "IN USE" $o; } && [ $((l<5)) = 1 ]; } || { k=$((k+1)); mv $o logs/disturbed/$n-$k.txt; }; }
for r in 1 2 3 4 5 6 7 8; do for i in 1 2 3; do run speed-new-$i $N; run speed-old-$i $O "10000 logins"; done; [ $(ls logs/speed-*.txt | wc -l) -ge 6 ] && break; done
echo DONE > logs/done
