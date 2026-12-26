#!/bin/zsh
# prof.sh BUILD(on1|off1|rust) N OUT: one run of the timing app with Instruments' Time Profiler attached to it from its start to its end
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4; T=/Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time
O=$S/baseline-time/$1; n=$2; t=$S/prof/$3; name=$(cat $O/bin/app-name); rm -rf $t.trace
child=; xc=; stop(){ [ -n "$xc" ] && kill -INT $xc 2>/dev/null; [ -n "$child" ] && kill -TERM $child 2>/dev/null; }; trap stop INT TERM HUP
sysctl -n vm.loadavg
VULTI_BENCH_DIR=$O/baseline-time/vaults/$n VULTI_BENCH_N=$n VULTI_BENCH_MODE=run VULTI_BENCH_LIMIT=60 $O/bin/launch /usr/bin/sandbox-exec -D HOME=$HOME -f $T/isolate.sb \
  "$O/bin/$name.app/Contents/MacOS/$name" -ApplePersistenceIgnoreState YES -AppleLanguages '(en)' > $t.log 2>&1 & child=$!
for i in {1..100}; do p=$(pgrep -P $child); [ -n "$p" ] && break; sleep 0.02; done
xcrun xctrace record --template 'Time Profiler' --attach $p --time-limit 60s --output $t.trace > $t.xc.log 2>&1 & xc=$!
wait $child; child=; wait $xc; xc=
tail -4 $t.xc.log; grep -e 'lock, drawn' -e 'one letter' -e '(All), drawn' -e DONE $t.log
