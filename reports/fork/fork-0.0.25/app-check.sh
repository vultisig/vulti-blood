#!/bin/bash
# app-check.sh <folder for the workspace> [package, default app]: the app's sources through the fork's 0.0.25 `blood check`, nothing built.
# After setup.sh fork (R as there). The toolkit is vulti/ui-all at workspace.sh's pin, unchanged; the std is the moved fork's
# with the std part of that branch's two commits. This is NOT the toolkit merged with upstream's 0.0.25.
set -eu; here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); R=${R:-/opt/b25}; to=$1 p=${2:-app}
unset BLOOD_STD_STORE BLOOD_DB; export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_JOBS=${BLOOD_JOBS:-2} BLOOD_CACHE_DIR=$R/use/app-check
pin=$(sed -n 's/^PIN=//p' $root/blood/ui_app/workspace.sh); B=$R/fork/blood; S=$R/src-app-check
git -C $R/src-fork cat-file -e $pin 2>/dev/null || git -C $R/src-fork fetch -q https://github.com/vultisig/blood vulti/ui-all
if [ "$(cat $R/app-check-of 2>/dev/null)" != $pin ]; then
 [ -d $S ] || git -C $R/src-fork worktree add -q --detach $S HEAD; git -C $S reset -q --hard HEAD
 for c in 438cd67e4 969c6db70; do git -C $S show $c -- std | git -C $S apply --3way - ; done
 [ ! -d $R/app-check-std ] || { chmod -R u+w $R/app-check-std; rm -r $R/app-check-std; }
 (cd $S && $B build --std-store $R/app-check-std); echo $pin > $R/app-check-of
fi
export BLOOD_STD_STORE=$R/app-check-std BLOOD_SRC=$R/src-fork; mkdir -p $R/app-check-bin; ln -sfn $B $R/app-check-bin/blood; export PATH=$R/app-check-bin:$PATH
sh $root/blood/ui_app/workspace.sh $to > /dev/null; cd $to; blood check $p
