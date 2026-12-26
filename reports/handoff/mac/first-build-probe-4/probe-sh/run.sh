#!/bin/zsh
# run.sh NAME VAULTDIR SCRIPT [A|B] [LIMIT]   one launch, under isolate.sb, ended by its own limit, the launcher's, or by pid
set -u
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4; n=$1; v=$S/vaults/$2; k=${4:-A}; lim=${5:-30}; mkdir -p $v $S/runs $S/shots/$n
child=; stop(){ [ -n "$child" ] && kill -TERM $child 2>/dev/null; child=; }; trap stop EXIT; trap 'stop; exit 4' INT TERM HUP
VULTI_PROBE_DIR=$v VULTI_PROBE_NAME="Test Mac $k" VULTI_PROBE_SCRIPT=$3 VULTI_PROBE_LIMIT=$lim VULTI_PROBE_SHOTS=$S/shots/$n VULTI_BENCH_LIMIT=$((lim+3)) \
  $S/${PR:-pr}/bin/launch /usr/bin/sandbox-exec -D HOME=$HOME -f ${SB:-/Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time/isolate.sb} \
  "$S/${PR:-pr}/bin/$k/Vulti Probe4.app/Contents/MacOS/Vulti Probe4" -ApplePersistenceIgnoreState YES -AppleLanguages "(${LANGS:-en})" > $S/runs/$n.log 2>&1 & child=$!
wait $child; child=
cat $S/runs/$n.log | cut -c1-260
