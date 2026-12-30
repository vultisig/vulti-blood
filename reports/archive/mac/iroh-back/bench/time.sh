#!/bin/zsh
# time.sh: the engines' sync over iroh, Blood's core and the Rust one turn about, with the relay-free copy of vulti-net (127.0.0.1 only; isolate.sb lets nothing out)
#   RUNS=5 SIZES="1000 10000" LOADMAX=4 WAIT=600; lines go to results.tsv: core, run, load, size, name, ms
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/iroh/bench; T=/Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time; mkdir -p $S/logs; child=
stop(){ [ -n "$child" ] && kill -TERM $child 2>/dev/null; child=; }; trap stop EXIT; trap 'stop; exit 4' INT TERM HUP
load(){ sysctl -n vm.loadavg | awk '{print $2}'; }
for n in ${=SIZES:-1000 10000}; do for r in $(seq ${RUNS:-5}); do for k in blood rust; do
  s=$SECONDS; while [ $(( $(load) >= ${LOADMAX:-4} )) = 1 ] && [ $((SECONDS-s)) -lt ${WAIT:-600} ]; do sleep 5; done
  l=$(load); f=$S/logs/iroh-$k-$n-$r.log
  VULTI_BENCH_N=$n VULTI_BENCH_LIMIT=180 $S/$k/bin/launch /usr/bin/sandbox-exec -D HOME=$HOME -f $T/isolate.sb $S/$k/bin/harness-local --baseline iroh $n > $f 2>&1 & child=$!; wait $child; child=
  awk -F'\t' -v k=$k -v r=$r -v l=$l '/^RESULT/{printf "%s\t%s\t%s\t%s\t%s\t%s\n",k,r,l,$2,$3,$4}' $f >> $S/results.tsv
  echo "$k $n $r load $l $(grep -h route $f) $(grep -q '^DONE' $f && echo done || echo "NOT DONE $(grep -e FAIL -e atal $f | head -2)")"
done; done; done; echo TIMES-DONE
