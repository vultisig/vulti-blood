#!/bin/bash
# run.sh: suite.sh 3/3, the same command, environment and rows, but plain 0.0.25 runs a file at once after it fails on the fork. One lane. Can be started again.
here=$(cd "$(dirname "$0")/.." && pwd); . /opt/vt/env.sh; export R=${R:-/opt/b25} BLOOD_NO_VERDICT_CACHE=1; . $here/env.sh fork
O=$R/res/suite; mkdir -p $O; T=$R/res/suite-3.txt; touch $T; export BLOOD_TEST_TIMEOUT_MS=240000
unset BLOOD_STD_STORE
SEED=$R/seed/blood
# 3<&-: the list below must not stay open in the test
run() { room; l=$O/$2.$(echo $3 | tr / _); (cd $1; timeout 1200 $SEED test $3 > $l 2>&1 3<&-); r=$?; echo "$2 $3 $r $(tail -1 $l | grep -oE 'picked=[0-9]+ .*' | cut -c1-90)" >> $T; }
# the cache grows faster than it prunes itself: under 15 GB free, the seed's own prune, between two files
prune() { [ $(df --output=avail -BG $R | tail -1 | tr -dc 0-9) -ge 15 ] || (cd $R/src-fork; echo "prune $(date -u +%T): $($SEED cache prune --max-gb 8 2>&1 | tail -1); $(df --output=avail -h $R | tail -1) free"); }
cp $here/res-D/files-3.txt $O/files-3
while read f <&3; do prune
 grep -q "^fork $f " $T || run $R/src-fork fork $f
 grep -q "^fork $f 0 " $T || grep -q 'no matching tests' $O/fork.$(echo $f | tr / _) || [ ! -f $R/src-plain/$f ] || grep -q "^plain $f " $T || run $R/src-plain plain $f
done 3< $O/files-3
echo "DONE fork files: $(grep -c '^fork' $T), not 0: $(awk '$1=="fork"&&$3!=0' $T | wc -l)"
