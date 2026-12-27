#!/bin/bash
cd SCRATCH; : > typing.txt
for r in 1 2 3; do for c in "after/typep" "after/typep --at-once" "before/typep" "before/typep --at-once" "after/typep-swift"; do
 until [ "$(uptime | sed 's/.*averages: //' | awk '{print ($1<4)}')" = 1 ]; do sleep 3; done
 echo "== $c, run $r $(date +%T) $(uptime | sed 's/.*averages/load/')"; ./$c 2>&1; echo "rc $?"; sleep 2; done; done >> typing.txt
