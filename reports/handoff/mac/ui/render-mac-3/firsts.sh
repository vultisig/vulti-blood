#!/bin/bash
# firsts.sh: the first hand-over in a new process. 60 films of the new build, 20 of the second run's; then stills, 20 and 20.
# A film's line: pictures with the arc shown, those with a whole ring (over 1190 accent pixels, as in run 2), the most and the mean pixels.
cd SCRATCH; mkdir -p st; : > firsts.txt
L(){ until [ "$(uptime | sed 's/.*averages: //' | awk '{print ($1<4)}')" = 1 ]; do sleep 3; done; uptime | sed 's/.*averages: //'; }
lock(){ ioreg -n Root -d1 -a | grep -c CGSSessionScreenIsLocked; }
film(){ l=$(L); ./arc $2 > f.tmp; awk -v n="$1 $3" -v l="$l" -v k=$(lock) '/-on A/{c++; s+=$4; if($4>m)m=$4; if($4>1190)d++; if(!t0)t0=$1; if($1-t0<0.12&&$4>e)e=$4} END{printf "film %s: pictures %d, whole ring in %d, most px %d, most in the first 0.12 s %d, mean %d, load %s, locked %s\n",n,c,d,m,e,s/(c?c:1),l,k}' f.tmp >> firsts.txt; [ $1 = new ] && [ $3 -le 3 ] && cp f.tmp film-new-$3.txt; }
still(){ l=$(L); rm -rf st/$1-$3; mkdir st/$1-$3; ./shots $2 st/$1-$3 > /dev/null; echo "still $1 $3: load $l, $(ls st/$1-$3 | tr '\n' ' ')" >> firsts.txt; }
for i in $(seq 60); do film new ./new/first $i; [ $((i%3)) = 0 ] && film before ./before/first $((i/3)); done
for i in $(seq 20); do still new ./new/first $i; still before ./before/first $i; done
echo done >> firsts.txt
