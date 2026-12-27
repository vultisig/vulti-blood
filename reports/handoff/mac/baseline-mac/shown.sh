#!/bin/zsh
# shown.sh : as compare.sh, but the unlock's clock runs until the list HOLDS all N logins (waitentries, looked at each 5 ms), not until the screen has its name.
E=SCRATCH/mac3/e60; cd $E; app=$E/vulti-ui; mkdir shown
for n in 1000 10000; do v=$E/uimem/vault-$n
 printf 'wait\tlocked\t8\npress\tUnlock\nwait\tnamefalse\t3\ntype\tVault name\tbench vault one\npress\tUnlock\nwait\thosting\t10\nsavekey\t/x/code.png\ntime\tshown\twaitentries\t%s\t60\nsleep\t2\npress\tLock\nwait\tlocked\t60\n' $n > $v/S.txt
 for r in 1 2 3 4 5; do ./gate.sh >> logs/shown-gate.txt; d=$E/shown/run-$n-$r; mkdir $d $d/x $d/link; cp -R $v/A $v/B $d/
  VULTI_TIMES=1 VULTI_XFER=$d/x VULTI_LINK=$d/link VULTI_NAME=B $app walk $d/B $v/B.txt > $d/B.log 2>&1 & b=$!
  VULTI_TIMES=1 VULTI_XFER=$d/x VULTI_LINK=$d/link VULTI_NAME=A $app walk $d/A $v/S.txt > $d/A.log 2>&1; wait $b
  B=$(awk -F'\t' '$1=="time"&&$2=="answered"{print $5}' $d/B.log); awk -F'\t' -v b=$B -v n=$n -v r=$r '$1=="time"&&$2=="shown"{printf "%s\t%s\t%.0f\t%.0f\n",n,r,($5+$3-b)/1000,($6-b)/1000}' $d/A.log >> shown/results.tsv; grep -H "^FAIL" $d/*.log
  rm -rf $d/A $d/B $d/x $d/link; done; done; echo DONE
