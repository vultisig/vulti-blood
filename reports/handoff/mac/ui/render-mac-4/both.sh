#!/bin/bash
# uncov.sh <build> <n>: the steps while another window of mine comes over all of the probe's for 1.37 s and goes for 0.9 s, again and again; writes when
cd "$(dirname "$0")"; now(){ python3 -c 'import time;print("%.4f"%time.clock_gettime(time.CLOCK_UPTIME_RAW))'; }
./filmstill sf/$1-both-$2 44 246 ./$1/sec steps > sec-$1-both-$2.txt 2>&1 & s=$!; sleep 1.5; : > sec-$1-both-$2.cov
while pgrep -P $s sec >/dev/null; do a=$(now); ./front 560 120 660 640 1.37; echo "$a $(now)" >> sec-$1-both-$2.cov; sleep 0.9; done; wait $s
