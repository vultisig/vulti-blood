#!/bin/zsh
# timings.sh: baseline-time/run.sh on attempt 3's builds and, for a like load, attempt 2's again; then the engines' harness; tailcat by tctime.sh
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3; T=/Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time
export RUNS=5 LOADMAX=4 WAIT=600 LIMIT=60
[ -f $S/a2/baseline-time/on1/results-attempt2.tsv ] || for k in on1 off1; do cp $S/a2/baseline-time/$k/results.tsv $S/a2/baseline-time/$k/results-attempt2.tsv; done
$T/run.sh $S/a4/baseline-time/on1 app; $T/run.sh $S/a4/baseline-time/off1 app
$T/run.sh $S/a4/baseline-time/off1 core bonjour
$S/a4/tctime.sh
echo finished
