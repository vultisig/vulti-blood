#!/bin/zsh
# sync1.sh before|after NAME : one first sync of 1,000 over Bonjour, under isolate.sb
E=SCRATCH/mac3/e75
l=$(sysctl -n vm.loadavg | awk '{print $2}')
/usr/bin/perl -e 'alarm shift; exec @ARGV or die' 90 /usr/bin/sandbox-exec -D HOME=$HOME -f $E/vb/reports/handoff/mac/baseline-time/isolate.sb $E/bin/h-$1 --baseline bonjour 1000 > $E/runs/sync/$2.log 2>&1 &
p=$!; wait $p
awk -F'\t' -v k=$1 -v r=$2 -v l=$l '/^RESULT/{printf "%s\t%s\t%s\t%s\t%s\n",k,r,l,$3,$4}' $E/runs/sync/$2.log >> $E/${OUT:-sync}.tsv
grep -q '^DONE' $E/runs/sync/$2.log || { echo "NOT DONE $2"; tail -5 $E/runs/sync/$2.log; }
