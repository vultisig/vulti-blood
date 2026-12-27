# mac-variants.sh <compiler dir> <folder made by mac/blood-ffi/build.sh --with checks/crash/mac-with>
# Builds the library again as plain, --symbols and --strip-blame, on the built-in back end and clang.
set -eu; V=$1; B=$(cd "$2" && pwd)
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_STD_STORE=$V/std-store BLOOD_CACHE_DIR=$B/cache
cd "$B/src/vulti_mac"
for cc in own clang; do for v in plain sym strip; do
  f=; [ $v = sym ] && f=--symbols; [ $v = strip ] && f=--strip-blame
  [ $cc = clang ] && export BLOOD_RELEASE_CC=clang || unset BLOOD_RELEASE_CC
  "$V/blood" build vulti_mac --release $f --emit staticlib --rt-prefix vulti_blood -o "$B/$cc.$v.a" 2>&1 | grep -v '^ ' | tail -1
done; done
