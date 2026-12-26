#!/bin/zsh
# app.sh BUILD NAME public|MAPURL: two copies of a probe build (pb: Blood's tailcat, pg: Go's) pair a test vault and unlock together, relay only. After public.sh of attempt 3.
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/relay; a=; b=; m=
stop(){ for p in $a $b $m; do kill -TERM $p 2>/dev/null; done; }; trap stop EXIT; trap 'stop; exit 4' INT TERM HUP
unset VULTI_PROBE_GOON; export PR=$1 SB=/Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/first-build-probe-3/isolate-public.sb TS_DEBUG_NEVER_DIRECT_UDP=1; n=$2
rm -f $S/xfer/pair.png $S/xfer/unlockm.png; rm -rf $S/vaults/zA $S/vaults/zB; cp -cR ${S:h}/a3/vaults/v2-base $S/vaults/zA
if [ $3 = public ]; then
  unset SSL_CERT_FILE; c=$(awk '{s+=$1} END{print s+0}' $S/public-count.txt); [ $((c+4)) -le 90 ] || { echo "over the budget"; exit 9; }; echo "4 app $1 $n $(date +%H:%M:%S) (and 2 HTTPS probes)" >> $S/public-count.txt
  mkdir -p $S/map301; python3 -c 'import json,sys; json.dump({"Regions":{"301":json.load(open(sys.argv[1]))}}, open(sys.argv[2],"w"))' ${S:h}/tc/tc-mac/region.json $S/map301/derpmap.json
  python3 -m http.server 64331 --bind 127.0.0.1 --directory $S/map301 >/dev/null 2>&1 & m=$!; sleep 1; export VULTI_PROBE_MAP=http://127.0.0.1:64331/derpmap.json
else export VULTI_PROBE_MAP=$3; fi
l=$(sysctl -n vm.loadavg | awk '{print $2}')
VULTI_PROBE_TYPE=_vbtestc._tcp $S/probe/run.sh $n-A zA $S/scripts/A.txt A 90 >/dev/null & a=$!
VULTI_PROBE_TYPE=_vbtestd._tcp $S/probe/run.sh $n-B zB $S/scripts/B.txt B 90 >/dev/null & b=$!; wait $a; wait $b
python3 $S/appsum.py $n $1 $l | tee -a $S/app.tsv
