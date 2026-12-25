#!/bin/bash
# del-go.sh : the deletion branch, a commit a rule, each typechecked and compiled
set -e
S=/private/tmp/claude-501/s/599319929471/scratchpad/smallrules; W=/Users/dev/Dev/Vulti/worktrees/align-rules; D=/Users/dev/Dev/Vulti/worktrees/align-rules-delete
[ "$(git -C $W log -6 --format=%s | wc -l | tr -d ' ')" = 6 ] && [ -z "$(git -C $W status --short)" ]
git -C $W worktree add -q -b align-rules-delete $D "$(git -C $W rev-parse HEAD)"
mkdir -p $D/bindings/kotlin-smoke/lib $D/bindings/android
cp $W/bindings/kotlin-smoke/lib/*.jar $D/bindings/kotlin-smoke/lib/; cp $W/bindings/android/* $D/bindings/android/
cd $D && . scripts/env.sh && cargo build --offline -q -j 6 -p vulti-ffi -p vulti-host -p vulti-relay
for r in limits joins items cards roster codes; do
  python3 $(dirname "$0")/del.py $D $r
  echo "== $r"
  for m in on off; do
    bash $S/types.sh $D $S/dt $m | tee $S/dt-$r-$m.txt | grep -v 'exit 0; 0 errors' || true
    [ "$(grep -c 'exit 0; 0 errors' $S/dt-$r-$m.txt)" = 6 ] || { echo "STOP types $m"; exit 1; }
    (cd $D/android && ./gradlew --offline --console=plain :vault:compileDebugUnitTestKotlin -Pvulti.rust=$m -x :vault:checkNativeLibs > $S/dt-$r-a$m.log 2>&1) || { echo "STOP android $m"; grep '^e:' $S/dt-$r-a$m.log | head; exit 1; }
    (cd $D/desktop && ./gradlew --offline --console=plain testClasses -Pvulti.rust=$m > $S/dt-$r-d$m.log 2>&1) || { echo "STOP desktop $m"; grep '^e:' $S/dt-$r-d$m.log | head; exit 1; }
  done
  git -C $D add -A; git -C $D commit -q -F $S/dmsg/$r; git -C $D log --oneline --shortstat -1 | cat
done
echo DEL DONE
