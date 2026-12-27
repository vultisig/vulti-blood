#!/bin/bash
# cov.sh: a spinner begins while the window is wholly covered (3.0 to 6.2 s); nothing else happens; then it is uncovered and watched for 5 s more
cd "$(dirname "$0")"
for r in 1 2 3 4; do for b in new before; do
 ./arc2 ./$b/firstq > cov-$b-$r.txt & a=$!; sleep 3.0; ./front 560 120 640 640 3.2 & f=$!; wait $f; u=$(python3 -c 'import time;print(time.clock_gettime(time.CLOCK_UPTIME_RAW))'); sleep 5; kill $(pgrep -P $a firstq); wait $a
 awk -v u=$u -v n="$b $r" '/-on A/{w=($4>1190); if($1<u){c++; d+=w} else {if($1<u+.5){e++; g+=w} else {h++; k+=w}; if(w)l=$1-u}} END{printf "%s: whole ring in %d of %d pictures while covered, %d of %d in the first 0.5 s after, %d of %d later; last %.2f s after uncovering\n",n,d,c,g,e,k,h,l}' cov-$b-$r.txt
done; done
