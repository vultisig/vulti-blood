# run.sh NAME SCRIPT LIMIT : the Swift test build on my own vault, my own Bonjour type, with parkit as the driver when PK is set
E=SCRATCH/mac3/e85; M=${E:h}; lim=$3
child=; stop(){ [ -n "$child" ] && kill -TERM $child 2>/dev/null; child=; }; trap stop EXIT; trap 'stop; exit 4' INT TERM HUP
VULTI_PROBE_LOOK=light VULTI_PROBE_TYPE=_vbparsw85._tcp VULTI_PROBE_DIR=$M/a3/vaults/e85sw VULTI_PROBE_NAME="Test Mac" VULTI_PROBE_SCRIPT=$2 VULTI_PROBE_LIMIT=$lim VULTI_PROBE_SHOTS=$E/sw/shots VULTI_PROBE_TREES=$E/sw/tree VULTI_PROBE_SUFFIX=-$1 VULTI_BENCH_LIMIT=$((lim+3)) \
 $M/a3/pr/bin/launch /usr/bin/sandbox-exec -D HOME=$HOME -f DEV/Vulti/vulti-blood/reports/handoff/mac/baseline-time/isolate.sb /usr/bin/env ${PK:+DYLD_INSERT_LIBRARIES=$E/parkit.dylib} ${PK:+PARKIT=$PK} \
 "$M/e12/dd/Build/Products/Release/Vulti Blood.app/Contents/MacOS/Vulti Blood" -ApplePersistenceIgnoreState YES -AppleLanguages '(en)' -NSRequiresAquaSystemAppearance NO > $E/sw/runs/$1.log 2>&1 < /dev/null & child=$!
wait $child; child=
