#!/bin/bash
# first.sh <build> <launches>: the first hand-over of a spinner in a new process, filmed each time
cd SCRATCH; for i in $(seq $2); do ./arc $1/first > first.tmp; awk -v i=$i -v l="$(uptime | sed 's/.*averages: //')" '/-on A/{c++; s+=$4; if($4>1190)d++; if(!t0)t0=$1; t1=$1} END{printf "%d pictures %d, whole ring in %d, mean %d, load %s\n",i,c,d,s/(c?c:1),l}' first.tmp; done
