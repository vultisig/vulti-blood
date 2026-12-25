#!/bin/bash
# suites.sh TAG WORKTREE [real] : Gradle, engine-test, six typechecks, the unmodified Apple harness; switch on and off
S=/private/tmp/claude-501/s/599319929471/scratchpad/smallrules; W=$2; O=$S/s-$1; mkdir -p $O; MODES="${MODES:-on off}"
cd $W || exit 1; . scripts/env.sh; [ -n "$APPLEONLY" ] || cargo build --offline -q -j 6 -p vulti-ffi -p vulti-host -p vulti-relay; git -C $W rev-parse HEAD
for m in $MODES; do
 if [ -z "$APPLEONLY" ]; then
 (cd $W/android && ./gradlew --offline --console=plain :vault:testDebugUnitTest --rerun -Pvulti.rust=$m -x :vault:checkNativeLibs > $O/android-$m.log 2>&1; echo "android $m exit $?"; grep -E 'FAILED' $O/android-$m.log | head)
 (cd $W/desktop && ./gradlew --offline --console=plain test --rerun --continue -Pvulti.rust=$m > $O/desktop-$m.log 2>&1; echo "desktop $m exit $?"; grep -E 'FAILED|tests completed' $O/desktop-$m.log | head)
 python3 - $W <<'P'
import glob,re,sys,os,time
for n,d in (('android','/android/vault/build/test-results/testDebugUnitTest'),('desktop','/desktop/build/test-results/test')):
    f=glob.glob(sys.argv[1]+d+'/*.xml')
    a=[list(map(int,re.search(r'tests="(\d+)" skipped="(\d+)" failures="(\d+)" errors="(\d+)"',open(p).read()).groups())) for p in f]
    print(n,'tests, skipped, failures, errors:',[sum(c) for c in zip(*a)],'oldest result',int(time.time()-min(map(os.path.getmtime,f))),'s ago')
P
 for e in all retireddecoy item; do VULTI_RUST=$m sh $W/android/engine-test/run.sh $([ $e = all ] || echo $e) > $O/engine-$m-$e.log 2>&1; echo "engine $e $m exit $?: $(grep -c "^ok" $O/engine-$m-$e.log) ok; $(tail -1 $O/engine-$m-$e.log | cut -c1-150)"; grep -E 'FAIL|error:' $O/engine-$m-$e.log | head -5; done
 bash $S/types.sh $W $O $m
 fi
 if ioreg -n Root -d1 | grep -q '"CGSSessionScreenIsLocked"=Yes'; then
  echo "screen locked: harness from a scratch copy without the file-protection write option"
  NOTYPE=1 bash $S/apple.sh $W $O $m
  cd $O/h-$m && for n in card-scan wifi-scan id-scan ssh net-lab; do ./harness --$n > $O/run-$m--$n.log 2>&1; echo "harness $m --$n exit $?: $(grep -c '^ok' $O/run-$m--$n.log) ok; $(tail -1 $O/run-$m--$n.log)"; done
 else echo "screen unlocked: harness unmodified"; bash $S/real.sh $W $O/apple-$m $m; fi
done
echo ALL DONE
