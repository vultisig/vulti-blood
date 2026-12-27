#!/bin/zsh
# uimem.sh PROGRAM VAULTS(OUT of compare-like vaults) : what the Blood app holds with no window, a vault of N logins; 3 runs a size.
E=SCRATCH/mac3/e60; cd $E; app=$1; K=$2; mkdir -p uimem; export BLOOD_UI_TEST_PASTEBOARD=vulti-e60
for n in 1000 10000; do
 v=$E/uimem/vault-$n; mkdir -p $v/x $v/link $v/A $v/B; for f in vb/blood/ui_app/scripts/compare/*.txt; do sed "s/COUNT/$n/g; s/MORE/$((n+1))/g" $f > $v/${f:t}; done
 for w in A B; do VULTI_XFER=$v/x VULTI_LINK=$v/link VULTI_NAME=$w $app walk $v/$w $v/make$w.txt > $v/make$w.log 2>&1 & done; wait; grep -H '^FAIL' $v/make?.log && exit 1
 printf 'wait\tlocked\t8\nhold\t5\npress\tUnlock\nwait\tnamefalse\t3\ntype\tVault name\tbench vault one\npress\tUnlock\nwait\thosting\t10\nsavekey\t/x/code.png\nwait\tunlocked\t60\nwaitentries\t%s\t5\nsleep\t8\nhold\t5\nnav\tquery:a\nnav\tquery:am\nnav\tquery:amber\nnav\tquery:mail\nhold\t3\nnav\tquery:\nnav\tadd\ntype\t#0\tnew-one.example\ntype\t#1\tada\ntype\t#2\tTest-1!new\npress\tSave\nwaitentries\t%s\t20\nsleep\t5\nhold\t5\npress\tLock\nwait\tlocked\t60\nsleep\t2\nhold\t5\n' $n $((n+1)) > $v/M.txt
 for r in 1 2 3; do d=$E/uimem/run-$n-$r; mkdir $d $d/x $d/link; cp -R $v/A $v/B $d/
  VULTI_XFER=$d/x VULTI_LINK=$d/link VULTI_NAME=B $app walk $d/B $v/B.txt > $d/B.log 2>&1 & b=$!
  VULTI_STAMPS=1 VULTI_XFER=$d/x VULTI_LINK=$d/link VULTI_NAME=A $app walk $d/A $v/M.txt > $d/A.log 2>&1 & a=$!
  ./samp $a > $d/samp.tsv; wait $a; echo "A exit $?" >> $d/A.log; wait $b; rm -rf $d/A $d/B $d/x $d/link; done; done; echo DONE
