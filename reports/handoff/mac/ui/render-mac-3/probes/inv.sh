#!/bin/bash
# inv.sh <n>: the first hand-over while another window of mine is in front: beside the probe's window, or over all of it
cd "$(dirname "$0")"
one(){ # build mode n
 b=$1; m=$2; d=st/i-$b-$m-$3; rm -rf $d; mkdir -p $d; q=$b; [ $b = before ] && q=befp
 ./shots ./$q/firstl $d > $d/log & s=$!; sleep 3.0
 case $m in beside) ./front 20 780 300 200 20 & f=$!;; over) ./front 560 120 640 640 3.2 & f=$!;; none) f=;; esac
 sleep 1.5; p=$(pgrep -P $s firstl); ./win $p > $d/win 2>&1; wait $s; [ -n "$f" ] && { kill $f; wait $f; } 2>/dev/null
 echo "$b $m $3 | $(for x in 23-on 24-run 25-run 26-run; do ./act $d/$x.png | cut -d' ' -f2-; done | tr '\n' ',') | at the still: $(tail -n +2 $d/win | tr '\n' ';' | tr -s ' ')"; }
for i in $(seq $1); do for m in beside over; do for b in new before; do one $b $m $i; done; done; done
