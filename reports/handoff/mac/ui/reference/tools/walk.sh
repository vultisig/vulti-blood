#!/bin/zsh
# walk.sh W light|dark default|small : a fresh copy of the filled vault, one walk
D=SCRATCH/mac3/e12; V=${D:h}/a3/vaults; w=$1; m=$2; s=$3; k=$w-$m-$s
[ $s = small ] && z="size	min" || z="size	900	652"
sed "s/^SIZE\$/$z/" $D/scripts/$w.txt > $D/scripts/$k.run
rm -rf $V/ref-$k; cp -R $V/ref-base $V/ref-$k
GOON=1 $D/run.sh $k ref-$k $D/scripts/$k.run $m $s 170 ${=EXTRA:-} > /dev/null; grep -E 'FAIL|DONE|LIMIT|TRAP|exit' $D/runs/$k.log
rm -rf $V/ref-$k
