#!/bin/zsh
E=SCRATCH/mac3/e75; cd $E; ./quiet.sh 1500; uptime
for i in $(seq 15); do o=(before after); (( i % 2 )) || o=(after before)
 for k in $o; do for w in $(seq 60); do (( $(sysctl -n vm.loadavg | awk '{print $2}') < 4 )) && break; sleep 5; done
  echo "$k-$i $(date +%T) load $(sysctl -n vm.loadavg) idle $(ioreg -c IOHIDSystem | awk '/HIDIdleTime/{print int($NF/1e9); exit}')"; ./sync1.sh $k $k-$i; sleep 2; done; done; uptime
