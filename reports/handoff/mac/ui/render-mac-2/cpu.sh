#!/bin/bash
# before, after, Swift in turn; top as in the first run (cpu2.sh there): 5 samples of 2 s after 5 s
cd SCRATCH; : > cpu.txt; : > cpu-frames.txt
c(){ n=$1; p=$2; sc=$3; until [ "$(uptime | sed 's/.*averages: //' | awk '{print ($1<4)}')" = 1 ]; do sleep 5; done
 $p --seconds 24 $sc >> cpu-frames.txt 2>&1 & q=$!; sleep 5; ws=$(pgrep -x WindowServer)
 echo "== $n $sc $(date +%T) $(uptime | sed 's/.*averages/load/')"; top -l 6 -s 2 -pid $q -pid $ws -stats pid,command,cpu,idlew,power | awk -v q=$q '$1==q || /WindowServer/' | tail -n +3
 for i in $(seq 40); do kill -0 $q 2>/dev/null || break; sleep 1; done; kill $q 2>/dev/null; wait $q; }
for r in 1 2 3; do for s in ring type list1000 spin; do
 b=./before/ui-frames; [ $s = spin ] && b=./before/ui-frames-spin
 echo "# before $s $r" >> cpu-frames.txt; c before $b $s
 echo "# after $s $r" >> cpu-frames.txt; c after ./after/ui-frames $s
 echo "# swift $s $r" >> cpu-frames.txt; c swift ./after/swift-frames $s
done; done >> cpu.txt
for r in 1 2 3; do for n in before after swift; do
 case $n in before) p=./before/ui-frames-spin;; after) p=./after/ui-frames;; swift) p=./after/swift-frames;; esac
 $p --seconds 14 spin > /dev/null 2>&1 & q=$!; sleep 10; echo "== $n spin round $r, 10 s in"; vmmap -summary $q 2>/dev/null | grep -E '^Physical footprint|^IOSurface|^IOAccelerator|^owned unmapped .graphics'; wait $q
done; done > mem-spin.txt
echo done >> cpu.txt
