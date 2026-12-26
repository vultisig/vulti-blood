#!/bin/zsh
# run.sh MODE...   each a process of its own under isolate.sb: 8 s limit of its own, 10 + 5 of the launcher's, ended by pid
set -u
O=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/first/probe-out; mkdir -p /private/tmp/claude-501/s/599319929471/scratchpad/mac3/first/shots /private/tmp/claude-501/s/599319929471/scratchpad/mac3/first/runs
child=; stop(){ [ -n "$child" ] && kill -TERM $child 2>/dev/null; child=; }
trap stop EXIT; trap 'stop; exit 4' INT TERM HUP
for m in $@; do
  v=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/first/vaults/$m-$RANDOM; mkdir -p $v
  VULTI_FIRST_DIR=$v VULTI_FIRST_MODE=$m VULTI_FIRST_SHOTS=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/first/shots VULTI_BENCH_LIMIT=10 $O/bin/launch /usr/bin/sandbox-exec -D HOME=$HOME -f /Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time/isolate.sb \
    "$O/bin/Vulti Blood.app/Contents/MacOS/Vulti Blood" -ApplePersistenceIgnoreState YES -AppleLanguages '(en)' > /private/tmp/claude-501/s/599319929471/scratchpad/mac3/first/runs/$m.log 2>&1 & child=$!
  wait $child; child=
  echo "== $m"; cut -c1-220 /private/tmp/claude-501/s/599319929471/scratchpad/mac3/first/runs/$m.log
done
pgrep -f "probe-out/bin/Vulti Blood.app" && echo "STILL ALIVE" || echo "nothing left running"
