#!/bin/zsh
# timings.sh: the timing agent's run.sh on the Blood builds; off1 = VULTI_RUST off as the baseline, on1 = on as Vulti Blood is built
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a2; T=/Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time
export RUNS=5 LOADMAX=4 WAIT=600 LIMIT=60
$T/run.sh $S/baseline-time/off1 app; $T/run.sh $S/baseline-time/on1 app
$T/run.sh $S/baseline-time/off1 core bonjour tailcat
echo finished
