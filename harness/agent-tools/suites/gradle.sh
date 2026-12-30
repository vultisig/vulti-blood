#!/bin/bash
# gradle.sh c|d WORKTREE mode : really runs both Gradle test tasks (--rerun)
S=${VB_OUT:?a folder for the logs}; W=$2; m=$3; O=$S/r2/$1/gradle-$m; mkdir -p $O; cd $W || exit 1; . $W/scripts/env.sh
(cd $W/android && ./gradlew --offline --console=plain :vault:testDebugUnitTest --rerun -Pvulti.rust=$m -x :vault:checkNativeLibs > $O/android.log 2>&1; echo "android $m exit $?"; grep '^BUILD' $O/android.log)
(cd $W/desktop && ./gradlew --offline --console=plain test --rerun --continue -Pvulti.rust=$m > $O/desktop.log 2>&1; echo "desktop $m exit $?"; grep -E '^BUILD|FAILED|tests completed' $O/desktop.log)
python3 - $W <<'P'
import glob,re,sys,os,time
for n,d in (('android','/android/vault/build/test-results/testDebugUnitTest'),('desktop','/desktop/build/test-results/test')):
    f=glob.glob(sys.argv[1]+d+'/*.xml')
    a=[list(map(int,re.search(r'tests="(\d+)" skipped="(\d+)" failures="(\d+)" errors="(\d+)"',open(p).read()).groups())) for p in f]
    print(n,'tests, skipped, failures, errors:',[sum(c) for c in zip(*a)],'oldest result',int(time.time()-min(map(os.path.getmtime,f))),'s ago')
P
