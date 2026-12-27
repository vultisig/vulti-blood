#!/bin/zsh
# quiet.sh SECONDS_MAX : until the 1-minute load is under 4 and nobody has touched the Mac for two minutes
idle() { ioreg -c IOHIDSystem | awk '/HIDIdleTime/{print int($NF/1e9); exit}'; }
s=$SECONDS; while true; do l=$(sysctl -n vm.loadavg | awk '{print $2}'); i=$(idle); (( l < 4 && i >= 120 )) && { echo "$(date +%T) quiet: load $l, idle $i s"; exit 0; }; (( SECONDS - s > $1 )) && { echo "$(date +%T) NOT quiet after $1 s: load $l, idle $i s"; exit 1; }; sleep 5; done
