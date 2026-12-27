#!/bin/zsh
# gate.sh [seconds idle, 120] : waits until nobody has touched the Mac for so long and the 1-minute load is under 4; 40 minutes at most.
n=${1:-120}; s=$SECONDS
idle(){ ioreg -c IOHIDSystem -d 4 | awk '/"HIDIdleTime"/{printf "%d", $NF/1e9; exit}'; }
while :; do i=$(idle); l=$(sysctl -n vm.loadavg | awk '{print $2}')
 [ $i -ge $n ] && [ $(( l < 4 )) = 1 ] && { echo "gate: idle $i s, $(uptime)"; exit 0; }
 [ $((SECONDS-s)) -gt 2400 ] && { echo "gate: GAVE UP idle $i load $l"; exit 1; }; sleep 5; done
