#!/bin/bash
# app-check.sh <folder for the workspace> [package, default app]: the app's sources through the fork's 0.0.25 `blood check`, nothing built.
# After setup.sh fork (R as there). The toolkit is the one blood/ui_app/workspace.sh takes with 0.0.25, and the std is that commit's
# own: it is built on this compiler, whose folder it leaves as it is, and adds to std what the toolkit calls.
set -eu; here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); R=${R:-/opt/b25}; to=$1 p=${2:-app}
unset BLOOD_STD_STORE BLOOD_DB; export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_JOBS=${BLOOD_JOBS:-2} BLOOD_CACHE_DIR=$R/use/app-check
pin=$(sed -n "s/.*'blood 0\.0\.25 '\*) PIN=\([0-9a-f]*\).*/\1/p" $root/blood/ui_app/workspace.sh); B=$R/fork/blood; S=$R/src-app-check
git -C $R/src-fork cat-file -e $pin 2>/dev/null || git -C $R/src-fork fetch -q --depth 1 https://github.com/vultisig/blood $pin
if [ "$(cat $R/app-check-of 2>/dev/null)" != $pin ]; then
 [ "$(git -C $R/src-fork rev-parse $pin:compiler)" = "$(git -C $R/src-fork rev-parse HEAD:compiler)" ] || { echo "app-check: the toolkit $pin is not built on this compiler" >&2; exit 1; }
 [ -d $S ] || git -C $R/src-fork worktree add -q --detach $S $pin; git -C $S reset -q --hard $pin
 [ ! -d $R/app-check-std ] || { chmod -R u+w $R/app-check-std; rm -r $R/app-check-std; }
 (cd $S && $B build --std-store $R/app-check-std); echo $pin > $R/app-check-of
fi
export BLOOD_STD_STORE=$R/app-check-std BLOOD_SRC=$R/src-fork; mkdir -p $R/app-check-bin; ln -sfn $B $R/app-check-bin/blood; export PATH=$R/app-check-bin:$PATH
sh $root/blood/ui_app/workspace.sh $to > /dev/null; cd $to
# The workspace is new each time; what was checked of it before is kept in a store of our own (blood/ui_app/db.sh).
db=$(sh $root/blood/ui_app/db.sh next $to); [ -z "$db" ] || export BLOOD_DB=$db
blood check $p
