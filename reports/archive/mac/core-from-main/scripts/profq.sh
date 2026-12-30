#!/bin/zsh
# profq.sh N BUILD...: the quick store's rebuild after an unlock at 10,000, by Instruments' samples as in attempt 4; builds in turn, N rounds, each below a load of 4
S=MAC3/e13; n=$1; shift
for r in $(seq $n); do for b in $@; do s=$SECONDS; while [ $(( $(sysctl -n vm.loadavg | awk '{print $2}') >= 4 )) = 1 ] && [ $((SECONDS-s)) -lt 240 ]; do sleep 5; done
  t=$S/prof/$b-$r; $S/prof2.sh $b 10000 $b-$r > $t.win 2>&1; echo "$b $r $(cat $t.meta)"; python3 $S/profcall.py $t.xml rebuildRanked keepActivity; rm -rf $t.trace $t.xml; done; done; echo PROFQ-DONE
