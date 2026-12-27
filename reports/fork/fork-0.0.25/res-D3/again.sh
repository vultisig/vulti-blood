#!/bin/bash
# again.sh cache|sanitizer: the second passes, both sides, whole files, each side with a new cache folder of its own. Rows into $R/res-<pass>/suite-3.txt, for sort.py.
# cache: BLOOD_NO_VERDICT_CACHE unset; the files that name it or count cached results, and those that failed on both sides.  sanitizer: after libclang-rt-23-dev; the files that name a sanitizer.
p=$1; here=$(cd "$(dirname "$0")/.." && pwd); . /opt/vt/env.sh; export R=${R:-/opt/b25}; . $here/env.sh fork
export BLOOD_TEST_TIMEOUT_MS=240000; unset BLOOD_STD_STORE BLOOD_NO_VERDICT_CACHE; SEED=$R/seed/blood A=$here/res-D/files-3.txt O=$R/res-$p/suite T=$R/res-$p/suite-3.txt; mkdir -p $O; touch $T
SAN='fsanitize|clang_rt|--(asan|tsan|ubsan|msan)'; cd $R/src-fork
if [ $p = cache ]; then { xargs grep -lE 'BLOOD_NO_VERDICT_CACHE|\.cached\b|cached=' < $A; awk '$1=="plain"&&$3!=0{print $2}' $R/res/suite-3.txt; } | sort -u > $O/files; else export BLOOD_NO_VERDICT_CACHE=1; xargs grep -lE -e "$SAN" < $A | sort -u > $O/files; fi
[ "$2" = list ] && { cat $O/files; exit; }
while read f <&3; do for s in fork plain; do [ -f $R/src-$s/$f ] && ! grep -q "^$s $f " $T || continue; room 12
 l=$O/$s.$(echo $f | tr / _); (cd $R/src-$s; BLOOD_CACHE_DIR=$R/use-$p/$s timeout 1200 $SEED test $f > $l 2>&1 3<&-); r=$?
 echo "$s $f $r $(tail -1 $l | grep -oE 'picked=[0-9]+ .*' | cut -c1-90)" >> $T; done; done 3< $O/files; echo DONE
