#!/bin/zsh
# both.sh SCRIPT...: the same scripts one after another on the same start vault, on the Blood build and on the Rust one; each keeps its own copy
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4
for k in pr prr; do v=x-$k; rm -rf $S/vaults/$v; cp -cR $S/vaults/v2-base $S/vaults/$v; rm -rf $S/xfer/auto $S/xfer/ext3.backup $S/xfer/out.backup $S/xfer/out.csv
 for s in $@; do PR=$k VULTI_PROBE_GOON=1 $S/probe/run.sh $s-$k $v $S/scripts/$s.txt A 110 > /dev/null; f=$S/runs/$s-$k.log; echo "$s $k: $(grep -c '  ok  ' $f) ok, $(grep -c '  FAIL' $f) fail, $(grep -c 'STOPPED BY A TRAP' $f) trap, $(tail -1 $f)"; grep '  FAIL' $f | cut -c10-200; done
 [ -f $S/xfer/out.backup ] && cp $S/xfer/out.backup $S/xfer/keep-out.backup
 rm -rf $S/vaults/$v; cp -cR $S/vaults/v2-base $S/vaults/$v; s=ext8; PR=$k VULTI_PROBE_GOON=1 $S/probe/run.sh $s-$k $v $S/scripts/$s.txt A 60 > /dev/null; f=$S/runs/$s-$k.log; echo "$s $k: $(grep -c "  ok  " $f) ok, $(grep -c "  FAIL" $f) fail, $(grep -c "STOPPED BY A TRAP" $f) trap"; grep "  FAIL" $f | cut -c10-200
 [ -f $S/xfer/out.csv ] && cp $S/xfer/out.csv $S/xfer/out-$k.csv; [ -f $S/xfer/ext3.backup ] && cp $S/xfer/ext3.backup $S/xfer/ext3-$k.backup.keep; done; echo ALL
