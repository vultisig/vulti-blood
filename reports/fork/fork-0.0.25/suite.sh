#!/bin/bash
# suite.sh <k>/<n>: every n-th test file of the compiler on the fork, beginning with the k-th; then each that failed on plain 0.0.25, by the same compiler.
# Can be stopped and started again. Needs setup.sh fork and setup.sh plain. "<side> <file> <rc> <totals>" into $R/res/suite-<k>.txt
here=$(cd "$(dirname "$0")" && pwd); . $here/env.sh fork; k=${1%/*} n=${1#*/}; O=$R/res/suite; mkdir -p $O; T=$R/res/suite-$k.txt; touch $T; export BLOOD_TEST_TIMEOUT_MS=240000
unset BLOOD_STD_STORE   # the tree under test brings its own std
SEED=$R/seed/blood
run() { room; l=$O/$2.$(echo $3 | tr / _); (cd $1; timeout 1200 $SEED test $3 > $l 2>&1); r=$?; echo "$2 $3 $r $(tail -1 $l | grep -oE 'picked=[0-9]+ .*' | cut -c1-90)" >> $T; }
(cd $R/src-fork; { find compiler -name '*_tests.blood'; git diff --name-only 427981f4d5a53da52eaa1f70b75170bd23c2de46 HEAD | grep '_tests\.blood$'; } | sort -u) | awk -v k=$k -v n=$n '(NR-1)%n+1==k' > $O/files-$k
while read f; do grep -q "^fork $f " $T || run $R/src-fork fork $f; done < $O/files-$k
awk '$1=="fork"&&$3!=0{print $2}' $T | while read f; do [ ! -f $R/src-plain/$f ] || grep -q "^plain $f " $T || run $R/src-plain plain $f; done
echo "fork files: $(grep -c '^fork' $T), not 0: $(awk '$1=="fork"&&$3!=0' $T | wc -l)"
