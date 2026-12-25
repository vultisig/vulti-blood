#!/bin/bash
set -u
# apps.sh WORKTREE OUT
W=$1; S=$2; mkdir -p $S; cd $W || exit 1; . scripts/env.sh
for m in ${MODES:-on off}; do
 (cd $W/android && ./gradlew --offline --console=plain :vault:testDebugUnitTest -Pvulti.rust=$m -x :vault:checkNativeLibs > $S/android-$m.log 2>&1; echo "android $m exit $?")
 (cd $W/desktop && ./gradlew --offline --console=plain test --continue -Pvulti.rust=$m > $S/desktop-$m.log 2>&1; echo "desktop $m exit $?"); grep -E '^BUILD|FAILED|tests completed' $S/desktop-$m.log
 python3 - <<'P'
import glob,re
for n,d in (('android','android/vault/build/test-results/testDebugUnitTest'),('desktop','desktop/build/test-results/test')):
    a=[list(map(int,re.search(r'tests="(\d+)" skipped="(\d+)" failures="(\d+)" errors="(\d+)"',open(p).read()).groups())) for p in glob.glob(d+'/*.xml')]
    print(n,'tests, skipped, failures, errors:',[sum(c) for c in zip(*a)])
P
 for e in all retireddecoy item; do VULTI_RUST=$m sh $W/android/engine-test/run.sh $([ $e = all ] || echo $e) > $S/engine-$m-$e.log 2>&1; echo "engine $e $m exit $?: $(grep -c "^ok" $S/engine-$m-$e.log) ok; $(tail -1 $S/engine-$m-$e.log)"; grep -E 'FAIL|error:' $S/engine-$m-$e.log | head; done
done
