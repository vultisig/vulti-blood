#!/bin/zsh
# one.sh VAULT(fresh|keep) SCRIPT [LIMIT]: one script on a copy of v2-base (or going on with the last copy)
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4; k=${PR:-pr}; v=o-$k
if [ "$1" = fresh ]; then rm -rf $S/vaults/o-$k; cp -cR $S/vaults/v2-base $S/vaults/o-$k; fi
VULTI_PROBE_GOON=1 $S/probe/run.sh $2-$k $v $S/scripts/$2.txt A ${3:-90} > /dev/null
f=$S/runs/$2-$k.log; echo "$2 $k: $(grep -c '  ok  ' $f) ok, $(grep -c '  FAIL' $f) fail, $(grep -c 'STOPPED BY A TRAP' $f) trap, $(tail -1 $f)"
