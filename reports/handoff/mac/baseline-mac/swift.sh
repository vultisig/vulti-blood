#!/bin/zsh
E=SCRATCH/mac3/e60; cd $E; O=$E/baseline-time/r5
RUNS=5 SIZES=1000 LIMIT=60 bt/run.sh $O app
RUNS=5 SIZES=10000 LIMIT=90 bt/run.sh $O app
MODES=mem RUNS=3 SIZES="1000 10000" LIMIT=240 bt/run.sh $O app
echo DONE
