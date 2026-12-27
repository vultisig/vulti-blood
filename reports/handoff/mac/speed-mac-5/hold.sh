#!/bin/zsh
# hold.sh <name> <threads> [stack] : one run held for 60 s after everything has ended, looked at from outside by its own pid.
E=SCRATCH/mac3/e81; cd $E; o=logs/hold-$1
[ "$3" = stack ] && export MallocStackLogging=1
HOLD=60 ZONES=1 BLOOD_THREADS=$2 $E/target/release/examples/speed memory blood $E/../e60/v10000.bin > $o.txt 2> $o.err & p=$!
unset MallocStackLogging
for i in {1..400}; do grep -q "log and the vault ended" $o.txt && break; sleep 0.1; done; sleep 1
ps -M $p | awk 'END{print NR-1, "threads"}' > $o.threads
heap -s $p > $o.heap 2>&1; vmmap -summary $p > $o.vmmap 2>&1
[ "$3" = stack ] && malloc_history $p -allBySize > $o.hist 2>&1
kill -0 $p && echo "still held after the tools" ; wait $p; echo "exit $?"
