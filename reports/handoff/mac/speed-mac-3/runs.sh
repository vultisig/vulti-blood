#!/bin/zsh
# runs.sh BUILD(main|patched) FILTER LABEL N : waits for a 1-minute load under 4 (300 s at most) before each
W=SCRATCH/mac3/e47; . $W/env.sh
b=$1; f=$2; l=$3; n=$4
[ $b = main ] && d=DEV/Vulti/vulti-blood || d=$W/patched
for i in $(seq $n); do s=$SECONDS
 while [ $(( $(sysctl -n vm.loadavg | awk '{print $2}') >= 4 )) = 1 ] && [ $((SECONDS-s)) -lt 300 ]; do sleep 5; done
 o=$W/logs/$l-$b-$i.txt; { echo "library $b, filter '$f', run $i"; echo "before: $(uptime)"; } > $o
 a=(); [ -n "$f" ] && a=("$f")
 CARGO_TARGET_DIR=$W/target-$b $d/mac/differential/speed.sh $W/lib-$b $a >> $o 2>&1; echo "exit $?" >> $o; echo "after: $(uptime)" >> $o
done; echo DONE $l $b
