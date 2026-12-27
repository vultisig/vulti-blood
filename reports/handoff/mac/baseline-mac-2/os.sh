#!/bin/zsh
# os.sh OUT [runs] [sizes] : the Blood app, open a login twice and save, samp beside it. kind "main": vulti-ui as main has it (jobs in line, on the first thread);
# kind "beside": vulti-ui-t (jobs on two threads, as the app with its window). A fresh copy of the vault each run.
E=${0:A:h}; cd $E; out=$1; runs=${2:-5}; sizes=(${=3:-1000 10000}); S=$E/vb/blood/ui_app/scripts/compare; mkdir -p $out; out=${out:A}
walk() { d=$1; who=$2; s=$3; a=$4; VULTI_TIMES=1 VULTI_XFER=$d/x VULTI_LINK=$d/link VULTI_NAME=$who exec $E/$a walk $d/$who $s; }
for n in $sizes; do v=$out/vault-$n; mkdir -p $v/x $v/link $v/A $v/B
 for f in $S/*.txt $E/osA.txt; do sed "s/COUNT/$n/g; s/MORE/$((n+1))/g" $f > $v/${f:t}; done
 ( walk $v A $v/makeA.txt vulti-ui ) > $v/makeA.log 2>&1 & ( walk $v B $v/makeB.txt vulti-ui ) > $v/makeB.log 2>&1 & wait
 grep -H '^FAIL' $v/make?.log && exit 1
 for r in $(seq $runs); do for k in main beside; do
  $E/gate.sh >> $out/gate.log; l=$(sysctl -n vm.loadavg | awk '{print $2}')
  app=vulti-ui; unset VULTI_BESIDE; [ $k = beside ] && { app=vulti-ui-t; export VULTI_BESIDE=1; }
  d=$out/$k-$n-$r; mkdir $d $d/x $d/link; cp -R $v/A $v/B $d/
  ( unset VULTI_BESIDE; walk $d B $v/B.txt vulti-ui ) > $d/B.log 2>&1 & b=$!
  ( walk $d A $v/osA.txt $app ) > $d/A.log 2>&1 & a=$!
  sleep 0.05; $E/samp $a > $d/samp.tsv 2> $d/samp.err; wait $a; wait $b
  echo "$k $n $r load $l idle after $(ioreg -c IOHIDSystem -d 4 | awk '/"HIDIdleTime"/{printf "%d", $NF/1e9; exit}') s, $(uptime)" >> $out/idle.log
  grep -H '^FAIL' $d/*.log; rm -rf $d/A $d/B $d/x $d/link; done; done; rm -rf $v/A $v/B; done; echo DONE
