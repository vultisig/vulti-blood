#!/bin/zsh
# swift.sh NAME SCRIPT LIMIT [args]: like e80/sec/sw/run.sh, own vault e83sw. -AppleKeyboardUIMode 2 on the command line counts for this one run alone: Tab reaches buttons
set -u
W=SCRATCH/mac3/e83/sw; A=SCRATCH/mac3/a3; n=$1; lim=$3; v=$A/vaults/e83sw; mkdir -p $v $W/shots $W/runs $W/xfer
child=; stop(){ [ -n "$child" ] && kill -TERM $child 2>/dev/null; child=; }; trap stop EXIT; trap 'stop; exit 4' INT TERM HUP
VULTI_PROBE_DIR=$v VULTI_PROBE_NAME="Test Mac B" VULTI_PROBE_SCRIPT=$2 VULTI_PROBE_LIMIT=$lim VULTI_PROBE_SHOTS=$W/shots VULTI_BENCH_LIMIT=$((lim+3)) \
  $A/pr/bin/launch /usr/bin/sandbox-exec -D HOME=$HOME -f DEV/vulti-blood/reports/handoff/mac/baseline-time/isolate.sb /usr/bin/env DYLD_INSERT_LIBRARIES=SCRATCH/mac3/e83/keykit.dylib KEYKIT=${KEYKIT:-/dev/null} \
  "SCRATCH/mac3/e33/sw/bin/Vulti Blood.app/Contents/MacOS/Vulti Blood" -ApplePersistenceIgnoreState YES -AppleLanguages '(en)' ${@:4} > $W/runs/$n.log 2>&1 & child=$!
wait $child; child=
