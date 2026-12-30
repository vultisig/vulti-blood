#!/bin/zsh
# memall.sh LABEL PROBE: the memory search in three launches: the vault gets 150 logins with the text; a fresh start, unlock, lock; a fresh start, use, lock
S=MAC3/e13; l=$1; export PR=$2
rm -rf $S/vaults/mem$l; cp -cR $S/vaults/v2-base $S/vaults/mem$l
for s in memmake memlock memuse; do $S/probe/run.sh $s-$l mem$l $S/scripts/$s.txt A 90 > /USER/null; echo "== $l $s: $(grep -c '  FAIL' $S/runs/$s-$l.log) fail, $(tail -1 $S/runs/$s-$l.log)"; grep -h -e MEMORY -e '  FAIL' $S/runs/$s-$l.log; done
