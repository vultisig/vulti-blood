#!/bin/zsh
# pair.sh NAME VAULT_A SCRIPT_A VAULT_B SCRIPT_B [LIMIT]   two launches at once, two folders, two identities
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a2; a=; b=
stop(){ kill -TERM $a $b 2>/dev/null; }; trap stop INT TERM HUP
PR=${PA:-pr} $S/probe/run.sh $1-A $2 $3 A ${6:-60} > /dev/null & a=$!; PR=${PB:-pr} $S/probe/run.sh $1-B $4 $5 B ${6:-60} > /dev/null & b=$!; wait $a; wait $b
for k in A B; do echo "=== $k"; grep -v -e DERPMap -e "not one of this" -e "connection dropped: closed" $S/runs/$1-$k.log | cut -c1-230; done
