#!/bin/zsh
# tctime.sh: the harness's sync over tailcat, Go against Blood, direct and relay-only, through the relay on this Mac; five runs of each, turn about
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4; T=/Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time; O=$S/baseline-time/off1; mkdir -p $O/logs
if [ "${1:-}" = one ]; then   # inside with-relay.sh
  k=$2; m=$3; n=$4; f=$5; [ $m = relay ] && export TS_DEBUG_NEVER_DIRECT_UDP=1
  export VULTI_BENCH_MAP=$(cat $RELAY/$k.url) VULTI_BENCH_N=$n VULTI_BENCH_LIMIT=120; b=bench-harness-ssl2; [ $k = go ] && b=bench-harness-go
  exec $O/bin/launch /usr/bin/sandbox-exec -D HOME=$HOME -f $T/isolate.sb $O/bin/$b --baseline tailcat $n -v > $f 2>&1
fi
for n in ${=SIZES:-1000 10000}; do for r in $(seq ${RUNS:-5}); do for k in blood go; do for m in direct relay; do
  s=$SECONDS; while [ $(( $(sysctl -n vm.loadavg | awk '{print $2}') >= 4 )) = 1 ] && [ $((SECONDS-s)) -lt 300 ]; do sleep 5; done
  l=$(sysctl -n vm.loadavg | awk '{print $2}'); f=$O/logs/tcv-$k-$m-$n-$r.log; $S/rl/with-relay.sh 150 $S/tctime3.sh one $k $m $n $f
  awk -F'\t' -v w=tailcat-$k-$m -v r=$r -v l=$l '/^RESULT/{printf "%s\t%s\t%s\t%s\t%s\t%s\n",w,r,l,$2,$3,$4}' $f >> $O/results-v.tsv
  grep -q '^DONE' $f || echo "NOT DONE: $k $m $n $r: $(grep -e FAIL -e atal $f | head -3)"; done; done; done; done
