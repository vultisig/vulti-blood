#!/bin/bash
cd "$(dirname "$0")"
until grep -q ^done firsts.txt; do sleep 3; done
L(){ until [ "$(uptime | sed 's/.*averages: //' | awk '{print ($1<4)}')" = 1 ]; do sleep 3; done; echo "$1 $(date +%T) $(uptime | sed 's/.*averages/load/') locked=$(ioreg -n Root -d1 -a | grep -c CGSSessionScreenIsLocked)" >> films-state.txt; }
for p in flip endp ringp; do for b in new befp; do [ $p$b = flipbefp ] && q=before/flip || q=$b/$p; L "$b $p"; ./arc2 ./$q > film-$p-$b.txt; done; done
for i in $(seq 20); do L "new ringf $i"; ./arc2 ./new/ringf > film-ringf-new-$i.txt; done
for b in new before; do L "$b still"; rm -rf st/c-$b; mkdir -p st/c-$b; ./shots ./$b/still st/c-$b > st/c-$b.txt; done
echo filmsdone >> films-state.txt
./all.sh
echo alldone >> films-state.txt
