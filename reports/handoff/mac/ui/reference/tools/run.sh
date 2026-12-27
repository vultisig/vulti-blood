#!/bin/zsh
# run.sh NAME VAULT SCRIPT light|dark [small] [LIMIT] [extra app args...]
set -u
D=SCRATCH/mac3/e12; M=${D:h}
n=$1; v=$M/a3/vaults/$2; look=$3; mode=$4; size=$5; lim=$6; shift 6
mkdir -p $v $D/shots/$n $D/tree/$n
sfx=-$mode; [ $size = small ] && sfx=$sfx-small
if [ $mode = dark ]; then a=(-AppleInterfaceStyle Dark); else a=(-NSRequiresAquaSystemAppearance YES); fi
[ -n "${GOON:-}" ] && export VULTI_PROBE_GOON=1
child=; stop(){ [ -n "$child" ] && kill -TERM $child 2>/dev/null; child=; }; trap stop EXIT; trap 'stop; exit 4' INT TERM HUP
VULTI_PROBE_LOOK=$mode VULTI_PROBE_TYPE=_vbtesta._tcp VULTI_PROBE_DIR=$v VULTI_PROBE_NAME="Test Mac" VULTI_PROBE_SCRIPT=$look VULTI_PROBE_LIMIT=$lim VULTI_PROBE_SHOTS=$D/shots/$n VULTI_PROBE_TREES=$D/tree/$n VULTI_PROBE_SUFFIX=$sfx VULTI_BENCH_LIMIT=$((lim+3)) \
  $M/a3/pr/bin/launch /usr/bin/sandbox-exec -D HOME=$HOME -f DEV/vulti-blood/reports/handoff/mac/baseline-time/isolate.sb \
  "$D/dd/Build/Products/Release/Vulti Blood.app/Contents/MacOS/Vulti Blood" -ApplePersistenceIgnoreState YES -AppleLanguages '(en)' $a "$@" > $D/runs/$n.log 2>&1 & child=$!
wait $child; child=
cut -c1-300 $D/runs/$n.log
