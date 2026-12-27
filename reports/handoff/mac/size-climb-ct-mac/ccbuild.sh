# ccbuild.sh <name>: the scratch compiler (e102/cc), and its own std store
. SCRATCH/mac3/e100/env.sh
H=SCRATCH/mac3/e102; mkdir -p $H/ccs/$1
cd $H/cc && env -u BLOOD_STD_STORE -u BLOOD_LIBLLVM -u BLOOD_SRC BLOOD_CACHE_DIR=$H/cache-cc nice -n 19 blood build --dev blood.drive.main -o $H/ccs/$1/blood; echo "cc rc $?"
cd $W && BLOOD_CACHE_DIR=$H/cache-$1 nice -n 19 $H/ccs/$1/blood build --std-store $H/ccs/$1/std; echo "std rc $?"
