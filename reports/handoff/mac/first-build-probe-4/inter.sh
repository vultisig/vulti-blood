#!/bin/zsh
# interleaved: one run of each build in turn, five rounds
for r in 1 2 3 4 5; do for b in on1 rust off1; do for n in 1000 10000; do SIZES=$n RUNS=1 LOADMAX=4 WAIT=240 /Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time/run.sh /private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4/baseline-time/$b app; done; done; echo "round $r $(date +%T)"; done; echo INTER-DONE
