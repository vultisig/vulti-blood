# check.sh <tag> <ws> <exe>: the walk, then the app's tests with the slow ones
. SCRATCH/mac3/e104/env.sh
o=$E/chk/$1; rm -rf $o; mkdir -p $o
nice -n 19 $V/blood/ui_app/walk.sh $3 $o/walk > $o/walk.txt 2>&1; tail -3 $o/walk.txt
[ -n "$NOTEST" ] || { nice -n 19 $V/blood/ui_app/test.sh $2 > $o/test.txt 2>&1; echo "test rc $?"; grep -aE 'passed|failed|^slow|FAILED' $o/test.txt | grep -v '^ok' | tail -12 | cut -c1-300; }
