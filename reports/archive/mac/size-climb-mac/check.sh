# check.sh <tag> <ws> <exe> <clone>: the app's tests, slow ones too, and the walk
. SCRATCH/e100/env.sh
V=$4; o=$E/chk/$1; rm -rf $o; mkdir -p $o
nice -n 19 $V/blood/ui_app/walk.sh $3 $o/walk > $o/walk.txt 2>&1; tail -3 $o/walk.txt
nice -n 19 $V/blood/ui_app/test.sh $2 > $o/test.txt 2>&1; echo "test rc $?"; grep -aE '[0-9]+ passed|passed|failed' $o/test.txt | grep -v '^ok' | tail -6 | cut -c1-200
