# sourced: idle waits until the one-minute load is under 4, the screen is unlocked and nobody touched keyboard or mouse for 60 s
hid(){ echo $(( $(ioreg -c IOHIDSystem -r -d1 -k HIDIdleTime | awk '/"HIDIdleTime"/{print $NF; exit}') / 1000000000 )); }
idle(){ local n=0; until [ "$(uptime | sed 's/.*averages: //' | awk '{print ($1<4)}')" = 1 ] && [ $(hid) -ge 120 ] && [ $(ioreg -n Root -d1 -a | grep -c CGSSessionScreenIsLocked) = 0 ]; do sleep 3; n=$((n+1)); done; [ $n -gt 0 ] && echo "waited $((n*3)) s until $(date +%T)" >> SCRATCH/mac3/e50/gate.txt; return 0; }
