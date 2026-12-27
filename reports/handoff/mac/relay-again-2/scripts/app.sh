#!/bin/zsh
# app.sh BUILD NAME public|MAPURL: two copies of a probe build (pb: Blood's tailcat, pg: Go's) pair a test vault and unlock together, relay only. After public.sh of attempt 3.
S=SCRATCH/mac3/e43; a=; b=; m=; w=
stop(){ for p in $a $b $m $w; do kill -TERM $p 2>/dev/null; done; }; trap stop EXIT; trap 'stop; exit 4' INT TERM HUP
unset VULTI_PROBE_GOON; export PR=$1 SB=DEV/Vulti/vulti-blood/reports/handoff/mac/first-build-probe-3/isolate-public.sb TS_DEBUG_NEVER_DIRECT_UDP=1; n=$2; case "$3" in public|http://127.0.0.1:*) ;; *) echo "no map: refused, the app would take its public one"; exit 8;; esac
rm -f $S/xfer/pair.png $S/xfer/unlockm.png; rm -rf $S/mac3/e15/vaults/zA $S/mac3/e15/vaults/zB; cp -cR ${S:h}/a3/vaults/v2-base $S/mac3/e15/vaults/zA
if [ $3 = public ]; then
  unset SSL_CERT_FILE; [ -e $S/runs/$n.used ] && { echo "$n was run already: never twice"; exit 9; }; [ $(cat $S/runs/T*.used 2>/dev/null | wc -l) -lt 2 ] || { echo "the two runs left were made"; exit 9; }; echo "$n $1 $(date +%T)" > $S/runs/$n.used
  mkdir -p $S/map301; python3 -c 'import json,sys; json.dump({"Regions":{"301":json.load(open(sys.argv[1]))}}, open(sys.argv[2],"w"))' ${S:h}/tc/tc-mac/region.json $S/map301/derpmap.json
  python3 -m http.server 64331 --bind 127.0.0.1 --directory $S/map301 >/dev/null 2>&1 & m=$!; sleep 1; export VULTI_PROBE_MAP=http://127.0.0.1:64331/derpmap.json
else export VULTI_PROBE_MAP=$3; fi
python3 -I $S/watch.py $S/runs/$n.conns ${LIM:-25} & w=$!
l=$(sysctl -n vm.loadavg | awk '{print $2}')
VULTI_PROBE_TYPE=_vbtestc._tcp $S/probe/run.sh $n-A zA $S/scripts/A.txt A 90 >/dev/null & a=$!
VULTI_PROBE_TYPE=_vbtestd._tcp $S/probe/run.sh $n-B zB $S/scripts/B.txt B 90 >/dev/null & b=$!; wait $a; wait $b; sleep 0.3; kill $w
python3 $S/appsum.py $n $1 $l | tee -a $S/app.tsv
