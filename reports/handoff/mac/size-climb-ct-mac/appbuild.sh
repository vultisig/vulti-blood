# appbuild.sh <compiler name> <tag>: the app from e102/b/<tag>/ws with the scratch compiler
. SCRATCH/mac3/e100/env.sh
H=SCRATCH/mac3/e102; o=$H/b/$2
export PATH=$H/ccs/$1:$PATH BLOOD_STD_STORE=$H/ccs/$1/std BLOOD_CACHE_DIR=$H/cache-$1 BLOOD_DIRECT_LD=0 BLOOD_CC=${LINK:-$V/mac/ui-shell/link/clang} BLOOD_RELEASE_CC=libllvm
cd $o/ws && nice -n 19 blood check app && VB_MAP=$o/app.map nice -n 19 blood build app.main --release -o $o/vulti-ui; echo "app rc $?"
cp $o/vulti-ui $o/st; strip -x $o/st 2>/dev/null; codesign --force --options runtime --timestamp=none -s - $o/st 2>/dev/null; echo "$2 linked $(stat -f %z $o/vulti-ui) signed $(stat -f %z $o/st)"
