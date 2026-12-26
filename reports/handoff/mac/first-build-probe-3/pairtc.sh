#!/bin/zsh
# pairtc.sh blood|go NAME VAULT_A SCRIPT_A VAULT_B SCRIPT_B [LIMIT]   as pair.sh, but the two cannot find each other over Bonjour: only tailcat joins
# them, through the relay on this Mac (rl/with-relay.sh). RELAYONLY=1: Tailscale's switch, read by both libraries, that keeps them off UDP.
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a3
if [ -z "${RELAY:-}" ]; then exec $S/rl/with-relay.sh $((${7:-60} + 20)) $0 $@; fi
k=$1; shift; a=; b=; p=${PU:-prl}; [ $k = go ] && p=prg
stop(){ kill -TERM $a $b 2>/dev/null; }; trap stop INT TERM HUP
export VULTI_PROBE_MAP=$(cat $RELAY/$k.url) PR=$p; [ -n "${RELAYONLY:-}" ] && export TS_DEBUG_NEVER_DIRECT_UDP=1
VULTI_PROBE_TYPE=_vbtesta._tcp $S/probe/run.sh $1-A $2 $3 A ${6:-60} > /dev/null & a=$!; VULTI_PROBE_TYPE=_vbtestb._tcp $S/probe/run.sh $1-B $4 $5 B ${6:-60} > /dev/null & b=$!; wait $a; wait $b
for x in A B; do echo "=== $x"; grep -v -e DERPMap -e "not one of this" -e "connection dropped: closed" $S/runs/$1-$x.log | cut -c1-230; done
