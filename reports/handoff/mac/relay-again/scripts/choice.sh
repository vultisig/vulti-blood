#!/bin/zsh
# choice.sh BUILD NAME VAULT MAPURL|public: one start of one device; no dials (none is allowed), iroh off. Its log's tailcat lines, what it keeps before and after, its connections.
S=MAC3/e15; w=; trap 'kill $w 2>/dev/null' EXIT; n=$2 v=$3
export PR=$1 SB=<long>.sb TS_DEBUG_NEVER_DIRECT_UDP=1 VULTI_PROBE_DIALS=0 VULTI_PROBE_AUTODIAL=off VULTI_PROBE_TYPE=_vbtestc._tcp; unset IROH
if [ "$4" = public ]; then unset SSL_CERT_FILE; export VULTI_PROBE_MAP=; [ -e $S/runs/$n.used ] && { echo "never twice"; exit 9; }; t=$(cat $S/runs/*.conns.pub 2>/dev/null | wc -l); [ $t -lt 68 ] || { echo "the budget: $t"; exit 9; }; echo $n > $S/runs/$n.used; elif [[ "$4" = http*://127.0.0.1:* ]]; then export VULTI_PROBE_MAP=$4; else echo "no map: refused"; exit 8; fi
echo "== $n ($1)  $(date +%T)"; echo "before: $(python3 -I $S/kept.py $v show)"
python3 -I $S/watch.py $S/runs/$n.conns 12 & w=$!; sleep 0.3
$S/probe/rcrun.sh $n $v $S/scripts/start.txt A 60 > /dev/null; sleep 0.3; kill $w
grep -E 'tailcat|probe: address|FAIL|TRAP|LIMIT|fatal|DONE|iroh|BUDGET' $S/runs/$n.log
echo "after:  $(python3 -I $S/kept.py $v show)"; echo "connections that left this Mac: $(grep -c '	' $S/runs/$n.conns)"
