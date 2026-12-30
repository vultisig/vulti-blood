#!/bin/zsh
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4; cd $S
for r in 1 2 3; do for b in on1 rust; do for n in 1000 10000; do
 w=$SECONDS; while [ $(( $(sysctl -n vm.loadavg | awk '{print $2}') >= 4 )) = 1 ] && [ $((SECONDS-w)) -lt 240 ]; do sleep 5; done
 o=$b-$n-$r; ./prof2.sh $b $n $o > prof/$o.win 2>&1; echo "$o $(cat prof/$o.meta) $(grep -E 'lock|letter' prof/$o.win | cut -f1,4 | tr '\n\t' '; ')"; done; done; done; echo PROF-DONE
