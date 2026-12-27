# ccf.sh <cc> <tag> [flags]: the final branch by a compiler of mine
. SCRATCH/e100/env.sh
c=$1 t=$2; shift 2; [ $c = std ] || export PATH=$E/ccs/$c:$PATH BLOOD_STD_STORE=$E/ccs/$c/std BLOOD_CACHE_DIR=$E/cache-$c
rm -rf $E/b/$t; mkdir -p $E/b/$t; cd $E/cwd; VB_MAP=$E/b/$t/app.map nice -n 19 $V/mac/ui-shell/app.sh $E/b/$t "$@" 2>&1 | tail -1
cp $E/b/$t/vulti-ui $E/b/$t/st; strip -x $E/b/$t/st 2>/dev/null; codesign --force --options runtime --timestamp=none -s - $E/b/$t/st 2>/dev/null; echo "$t signed $(stat -f %z $E/b/$t/st)"
