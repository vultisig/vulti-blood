#!/bin/zsh
# t4.sh: baseline-time/run.sh on this attempt's two builds and on the Rust build, one after another; then the engines' harness; then tailcat
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4; T=/Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time
export RUNS=5 LOADMAX=4 WAIT=240 LIMIT=60
for k in on1 rust off1; do $T/run.sh $S/baseline-time/$k app; echo "$k app $(date +%T)"; done
for k in off1 rust; do $T/run.sh $S/baseline-time/$k core; echo "$k core $(date +%T)"; done
$T/run.sh $S/baseline-time/off1 bonjour; echo "bonjour $(date +%T)"
$S/tctime.sh; echo finished
