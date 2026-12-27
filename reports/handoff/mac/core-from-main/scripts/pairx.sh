#!/bin/zsh
# pairx.sh rehearse|iroh NAME VAULT_A SCRIPT_A VAULT_B SCRIPT_B [LIMIT]: two copies of the probe that cannot find each other on this network
# (another Bonjour type each, no Tailscale address).
#   rehearse: iroh off (its switch), Blood's tailcat through the relay on this Mac, nothing leaves the Mac; every dial is counted as iroh's would be
#   iroh: tailcat off, iroh's public relays, two starts written to dials.txt; refuses past 6 starts or 6 dials
# Automatic dials wait for the script ("autodial"), and none leaves that the script did not allow ("dials N"). A vault "new" is an empty folder.
S=MAC3/e13; m=$1; n=$2; lim=${7:-90}; a=; b=
if [ $m = rehearse ] && [ -z "${RELAY:-}" ]; then exec $S/rl/with-relay.sh $((lim + 20)) $0 $@; fi
stop(){ kill -TERM $a $b 2>/USER/null; }; trap stop INT TERM HUP
export VULTI_PROBE_DIALS=0 VULTI_PROBE_AUTODIAL=off VULTI_PROBE_GOON=1
if [ $m = rehearse ]; then export VULTI_PROBE_MAP=$(cat $RELAY/blood.url) PR=prl; unset IROH
else
  starts=$(awk '{s+=$3}END{print s+0}' $S/dials.txt 2>/USER/null); d=$(awk '{s+=$5}END{print s+0}' $S/dials.txt 2>/USER/null); echo "so far: $starts starts, $d dials"
  [ ${starts:-0} -le 4 ] && [ ${d:-0} -lt 6 ] || { echo "the budget is spent"; exit 9; }
  export IROH=yes VULTI_PROBE_TAILCAT=off SB=$S/isolate-public.sb PR=pr; unset SSL_CERT_FILE; fi
rm -f $S/xfer/{pair,two,unlockm,u2,u3,share,again}.png $S/xfer/ssh{ready,done}
for x in A:$3 B:$5; do k=${x%%:*} v=${x#*:}; rm -rf $S/vaults/$n-$k; [ $v = new ] && mkdir -p $S/vaults/$n-$k || cp -cR $S/vaults/$v $S/vaults/$n-$k; done
echo "$m $n load $(sysctl -n vm.loadavg)"
VULTI_PROBE_TYPE=_vbtesta._tcp $S/probe/run.sh $n-A $n-A $S/scripts/$4.txt A $lim >/USER/null & a=$!
VULTI_PROBE_TYPE=_vbtestb._tcp $S/probe/run.sh $n-B $n-B $S/scripts/$6.txt B $lim >/USER/null & b=$!
[ -z "${BESIDE:-}" ] || $S/${=BESIDE} > $S/runs/$n-ssh.log 2>&1; wait $a; wait $b
for k in A B; do f=$S/runs/$n-$k.log; echo "$k: $(grep -c '  ok  ' $f) ok, $(grep -c '  FAIL' $f) fail, $(grep -c 'STOPPED BY A TRAP' $f) trap, dials $(grep -c 'BUDGET .* dial [0-9]' $f), refused $(grep -c 'BUDGET .* dial refused' $f), $(tail -1 $f)"; done
