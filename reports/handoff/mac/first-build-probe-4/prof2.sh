#!/bin/zsh
# prof2.sh BUILD(on1|off1|rust) N OUT: one run of the timing app with Instruments' Time Profiler attached; its log lines stamped with the clock, so that
# "lock" and "open one letter" can be cut out of the trace. Then the time-profile table exported and the two windows summed up.
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4; T=/Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time
O=$S/baseline-time/$1; n=$2; t=$S/prof/$3; name=$(cat $O/bin/app-name); rm -rf $t.trace $t.log $t.fifo; mkfifo $t.fifo
child=; xc=; stop(){ [ -n "$xc" ] && kill -INT $xc 2>/dev/null; [ -n "$child" ] && kill -TERM $child 2>/dev/null; }; trap stop INT TERM HUP
echo "load $(sysctl -n vm.loadavg)" > $t.meta
python3 -uc 'import sys,time
for l in iter(sys.stdin.readline,""): print("%.3f\t%s"%(time.time(),l),end="",flush=True)' < $t.fifo > $t.log & py=$!
VULTI_BENCH_DIR=$O/baseline-time/vaults/$n VULTI_BENCH_N=$n VULTI_BENCH_MODE=run VULTI_BENCH_LIMIT=60 $O/bin/launch /usr/bin/sandbox-exec -D HOME=$HOME -f $T/isolate.sb \
  "$O/bin/$name.app/Contents/MacOS/$name" -ApplePersistenceIgnoreState YES -AppleLanguages '(en)' > $t.fifo 2>&1 & child=$!
for i in {1..200}; do p=$(pgrep -P $child); [ -n "$p" ] && break; sleep 0.01; done
xcrun xctrace record --template 'Time Profiler' --attach $p --time-limit 60s --output $t.trace > $t.xc.log 2>&1 & xc=$!
wait $child; child=; wait $xc; xc=; wait $py; rm -f $t.fifo; tail -3 $t.xc.log
xcrun xctrace export --input $t.trace --toc > $t.toc.xml
xcrun xctrace export --input $t.trace --xpath '/trace-toc/run[@number="1"]/data/table[@schema="time-profile"]' > $t.xml; ls -la $t.xml | awk '{print $5}'
python3 - $t <<'P'
import sys,re,datetime
t=sys.argv[1]; m=re.search(r'<start-date>(.*?)</start-date>',open(t+'.toc.xml').read()); s=datetime.datetime.fromisoformat(m.group(1)).timestamp()
for l in open(t+'.log'):
    a,_,r=l.partition('\t')
    m=re.match(r'RESULT\t\d+\t(lock, drawn|list: open one letter \(A\), drawn|list: open one letter \(A\), settled)\t([\d.]+)',r)
    if m:
        e=(float(a)-s)*1000; print(m.group(1).replace(' ','_').replace(',',''),round(e-float(m.group(2))),round(e),m.group(2),sep='\t')
P
