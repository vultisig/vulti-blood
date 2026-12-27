#!/bin/zsh
# rounds.sh N BUILD...: one run of each build in turn, N rounds, 1,000 and 10,000 logins; starts below a load of 4 (waits 240 s, then runs and the load is in the line)
S=MAC3/e13/baseline-time; n=$1; shift
for r in $(seq $n); do for b in $@; do for z in 1000 10000; do SIZES=$z RUNS=1 LOADMAX=4 WAIT=240 LIMIT=60 HOME/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time/run.sh $S/$b app; done; done; echo "round $r $(date +%T) $(uptime | sed 's/.*averages/load/')"; done; echo ROUNDS-DONE
