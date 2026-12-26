#!/bin/zsh
# multi.sh LIMIT V:SCRIPT:K ...   several copies at once, each its own vault folder and bundle id (K is A, B or C)
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4; lim=$1; shift; typeset -a ps
stop(){ for p in $ps; do kill -TERM $p 2>/dev/null; done; }; trap stop INT TERM HUP
export VULTI_PROBE_GOON=1
for x in $@; do v=${x%%:*}; r=${x#*:}; s=${r%%:*}; k=${r##*:}; $S/probe/run.sh $s-${PR:-pr} $v $S/scripts/$s.txt $k $lim > /dev/null & ps+=$!; done
for p in $ps; do wait $p; done
for x in $@; do r=${x#*:}; s=${r%%:*}; f=$S/runs/$s-${PR:-pr}.log; echo "$s: $(grep -c '  ok  ' $f) ok, $(grep -c '  FAIL' $f) fail, $(grep -c 'STOPPED BY A TRAP' $f) trap, $(tail -1 $f)"; done
