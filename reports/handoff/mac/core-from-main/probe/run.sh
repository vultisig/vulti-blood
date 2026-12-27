#!/bin/zsh
# run.sh NAME VAULTDIR SCRIPT [A|B] [LIMIT]   one launch, under isolate.sb, ended by its own limit, the launcher's, or by pid
set -u
# iroh's own switch (net.iroh.off) is set for every launch but one with IROH=yes; that one is written to dials.txt
if [ "${IROH:-}" = yes ]; then off=(); export VULTI_PROBE_IROHSTART=yes; else off=(-net.iroh.off YES); unset VULTI_PROBE_IROHSTART; fi
S=MAC3/e13; n=$1; v=$S/vaults/$2; k=${4:-A}; lim=${5:-30}; mkdir -p $v $S/runs $S/shots/$n
child=; stop(){ [ -n "$child" ] && kill -TERM $child 2>/USER/null; child=; }; trap stop EXIT; trap 'stop; exit 4' INT TERM HUP
VULTI_PROBE_DIR=$v VULTI_PROBE_NAME="Test Mac $k" VULTI_PROBE_SCRIPT=$3 VULTI_PROBE_LIMIT=$lim VULTI_PROBE_SHOTS=$S/shots/$n VULTI_BENCH_LIMIT=$((lim+3)) \
  $S/${PR:-pr}/bin/launch /usr/bin/sandbox-exec -D HOME=$HOME -f ${SB:-HOME/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time/isolate.sb} \
  "$S/${PR:-pr}/bin/$k/Vulti Probe6.app/Contents/MacOS/Vulti Probe6" -ApplePersistenceIgnoreState YES -AppleLanguages '(en)' $off > $S/runs/$n.log 2>&1 & child=$!
wait $child; child=
[ "${IROH:-}" = yes ] && echo "$n $(date +%T) $(grep -c 'BUDGET iroh start [0-9]' $S/runs/$n.log) start, $(grep -c 'BUDGET iroh dial [0-9]' $S/runs/$n.log) dials, load $(sysctl -n vm.loadavg)" >> $S/dials.txt
cat $S/runs/$n.log | cut -c1-260
