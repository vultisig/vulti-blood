#!/bin/zsh
# pairiroh.sh NAME PROBE_A PROBE_B [direct|relay|both]: two copies of the probe app that can only meet over iroh (other Bonjour types, no Tailscale
# address, tailcat off), from the one-device test vault. direct: as the app has it. relay: iroh kept to its relay. both: tailcat on too, by the relay
# on this Mac (run inside rl/with-relay.sh, with the tailcat for tests). Public relays of iroh. Every run is written to dials.txt.
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/iroh; n=$1; m=${4:-direct}; a=; b=
stop(){ kill -TERM $a $b 2>/dev/null; }; trap stop EXIT; trap 'stop; exit 4' INT TERM HUP
export SB=$S/isolate-public.sb
if [ $m = both ]; then export VULTI_PROBE_MAP=$(cat $RELAY/blood.url); else export VULTI_PROBE_TAILCAT=off; unset SSL_CERT_FILE; fi
[ $m = relay ] && export VULTI_PROBE_IROH=relay
rm -f $S/xfer/pair.png $S/xfer/unlockm.png; rm -rf $S/vaults/$n-A $S/vaults/$n-B; cp -cR $S/vaults/v2-base $S/vaults/$n-A
echo "$n $m $2/$3 load $(sysctl -n vm.loadavg)" | tee -a $S/dials.txt
PR=$2 VULTI_PROBE_TYPE=_vbtesta._tcp $S/probe/run.sh $n-A $n-A $S/scripts/irohA.txt A 120 >/dev/null & a=$!
PR=$3 VULTI_PROBE_TYPE=_vbtestb._tcp $S/probe/run.sh $n-B $n-B $S/scripts/irohB.txt B 120 >/dev/null & b=$!; wait $a; wait $b; a=; b=
for x in A B; do f=$S/runs/$n-$x.log; echo "=== $x: $(grep -c '  ok  ' $f) ok, $(grep -c '  FAIL' $f) fail, $(grep -c 'STOPPED BY A TRAP' $f) trap"; done
grep -h -c -e 'connected over iroh' $S/runs/$n-B.log
