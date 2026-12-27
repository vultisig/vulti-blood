# exe.sh <compiler dir> <out dir>: the probe program, plain and --symbols, on both back ends.
set -eu; V=$1; mkdir -p "$2"; O=$(cd "$2" && pwd); here=$(cd "$(dirname "$0")" && pwd)
rm -rf "$O/src"; cp -r "$here/exe" "$O/src"; cd "$O/src"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_STD_STORE=$V/std-store BLOOD_CACHE_DIR=$O/cache
for v in plain sym; do f=; [ $v = sym ] && f=--symbols
  "$V/blood" build crash_exe.main --release $f -o "$O/own.$v"
  BLOOD_RELEASE_CC=clang "$V/blood" build crash_exe.main --release $f -o "$O/clang.$v"
done
