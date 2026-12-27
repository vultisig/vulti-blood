# build.sh <tag> [flags]: workspace from the clone $V, the app, its map and (if new) the bundle's helpers. EXTRA env passes through.
. SCRATCH/e100/env.sh
[ -z "$CCN" ] || { export PATH=$E/ccs/$CCN:$PATH BLOOD_STD_STORE=$E/ccs/$CCN/std BLOOD_CACHE_DIR=$E/cache-$CCN; }
t=$1; shift; o=$E/b/$t; mkdir -p $o
[ -z "$BLOOD_DIFF_SRC" ] || export BLOOD_SRC=$BLOOD_DIFF_SRC UI_REV=$BLOOD_DIFF_REV
export BLOOD_DIRECT_LD=0 BLOOD_CC=$E/cc/clang BLOOD_RELEASE_CC=${RCC:-libllvm}
cd $E/cwd && $V/blood/ui_app/workspace.sh $o/ws > $o/ws.log 2>&1; echo "ws rc $?"
cd $o/ws && VB_MAP=$o/app.map nice -n 19 blood build app.main --release "$@" -o $o/vulti-ui; echo "app rc $?"
sz() { stat -f %z "$1"; }
cp $o/vulti-ui $o/st; strip -x $o/st 2>/dev/null; codesign --force --options runtime --timestamp=none -s - $o/st 2>/dev/null
echo "$t linked $(sz $o/vulti-ui) stripped+signed $(sz $o/st)"
