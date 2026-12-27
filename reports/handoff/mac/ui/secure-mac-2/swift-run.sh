#!/bin/zsh
# run.sh NAME SCRIPT LIMIT : first-build-probe-3/run.sh, with the re-signed copy of the probe build; own vault e33sw
set -u
W=SCRATCH/mac3/e33/sw; A=SCRATCH/mac3/a3; n=$1; lim=$3; v=$A/vaults/e33sw; mkdir -p $v
child=; stop(){ [ -n "$child" ] && kill -TERM $child 2>/dev/null; child=; }; trap stop EXIT; trap 'stop; exit 4' INT TERM HUP
VULTI_PROBE_DIR=$v VULTI_PROBE_NAME="Test Mac B" VULTI_PROBE_SCRIPT=$2 VULTI_PROBE_LIMIT=$lim VULTI_PROBE_SHOTS=$W/shots VULTI_BENCH_LIMIT=$((lim+3)) \
  $A/pr/bin/launch /usr/bin/sandbox-exec -D HOME=$HOME -f DEV/vulti-blood/reports/handoff/mac/baseline-time/isolate.sb \
  "$W/bin/Vulti Blood.app/Contents/MacOS/Vulti Blood" -ApplePersistenceIgnoreState YES -AppleLanguages '(en)' > $W/runs/$n.log 2>&1 & child=$!
wait $child; child=
