#!/bin/bash
# after chain.sh: 60 more first launches with every film kept, then CPU, then Instruments
cd "$(dirname "$0")"; mkdir -p f2; : > firsts2.txt
idle(){ echo $(( $(ioreg -c IOHIDSystem -r -d1 -k HIDIdleTime | awk '/"HIDIdleTime"/{print $NF; exit}') / 1000000000 )); }
until grep -q ^alldone films-state.txt 2>/dev/null; do sleep 3; done
for i in $(seq 60); do until [ "$(uptime | sed 's/.*averages: //' | awk '{print ($1<4)}')" = 1 ]; do sleep 3; done
 ./arc2 ./new/first > f2/$i.txt; awk -v i=$i -v l="$(uptime | sed 's/.*averages: //')" -v u=$(idle) '/-on A/{c++; s+=$4; if($4>m)m=$4; if($4>1190)d++; if($4==0)z++} END{printf "film new %d: pictures %d, whole ring in %d, none in %d, most px %d, mean %d, load %s, no key or mouse for %s s after it\n",i,c,d,z,m,s/(c?c:1),l,u}' f2/$i.txt >> firsts2.txt; done
echo done >> firsts2.txt
(while :; do echo "$(date +%T) $(idle)"; sleep 5; done) > idle.txt & k=$!
./cpu.sh; ./instr.sh; kill $k; echo alldone2 >> films-state.txt
