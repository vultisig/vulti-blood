#!/bin/zsh
# mixed.sh NAME: Go's tailcat (A) and Blood's (B) in two copies of the app, one relay on this Mac
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a3
if [ -z "${RELAY:-}" ]; then exec $S/rl/with-relay.sh 70 $0 $@; fi
rm -f $S/xfer/unlockm.png; rm -rf $S/vaults/mA $S/vaults/mB; cp -cR $S/vaults/paired-A $S/vaults/mA; cp -cR $S/vaults/paired-B $S/vaults/mB
A=${1:-go}; B=blood; pa=prg; pb=prl; [ $A = blood ] && { B=go; pa=prl; pb=prg; }
PR=$pa VULTI_PROBE_MAP=$(cat $RELAY/$A.url) VULTI_PROBE_TYPE=_vbtesta._tcp $S/probe/run.sh mix-$A-A mA $S/scripts/unlockAm.txt A 40 >/dev/null & a=$!
PR=$pb VULTI_PROBE_MAP=$(cat $RELAY/$B.url) VULTI_PROBE_TYPE=_vbtestb._tcp $S/probe/run.sh mix-$A-B mB $S/scripts/unlockBm.txt B 40 >/dev/null & b=$!; trap 'kill -TERM $a $b 2>/dev/null' INT TERM HUP; wait $a; wait $b
for x in A B; do echo "== shows the code: $A; $x"; grep -e 'tailcat' -e FAIL -e linked -e DONE -e exit $S/runs/mix-$A-$x.log | cut -c1-180; done
