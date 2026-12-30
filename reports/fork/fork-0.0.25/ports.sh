#!/bin/bash
# ports.sh <own|clang> <port ...>: each port's library and its whole harness beside the Rust. One line each into $R/res/ports.txt
here=$(cd "$(dirname "$0")" && pwd); . $here/env.sh fork; b=$1; shift; D=$R/ports-$b; mkdir -p $D $R/res
[ $b = clang ] && export BLOOD_RELEASE_CC=clang
(cd $REPO && git archive HEAD) | tar x -C $D; cd $D
git apply $here/../../crypto/linux-keys-harness.patch || exit 1   # keys links on Linux only with it; unpacked anew at each start
$B --version > BLOOD_VERSION; git -C $REPO log -1 --format='%h' > $R/res/of
# A harness without a build-blood.sh is a member of the workspace and loads a shared library, which on Linux clang always compiles: own is made by builtin-lib.sh.
# Link-time optimisation is off for the workspace's Rust, as in reports/crypto/linux-all-modules.md; Blood's libraries are not touched by it.
build() { [ ! -f harness/$m/build-blood.sh ] || { sh harness/$m/build-blood.sh; return; }
 l=
 case $m in device|vaults) l=$D/target/crypto/libvulti_crypto.so; [ -f $l ] || { cargo fetch --locked && JOBS=3 CARGO_TARGET_DIR=$D/target/m-cseam sh crypto-seam/build.sh; } || return;; esac
 sh scripts/build-blood.sh $m || return; [ $b = clang ] || VB_LINK=$l sh scripts/builtin-lib.sh blood/$m $m target/blood/libvb_$m.so; }
for m in "$@"; do room; s=$(date +%s)
 [ $m != sites ] || { echo "$b sites NOT RUN: harness/sites calls no Blood (the Rust beside the apps, needs swiftc); blood/sites is siterules" | tee -a $R/res/ports.txt; continue; }
 # The target folder is named after the back end: with one for both, cargo kept the first folder's build script, and "clang" linked own's library again.
 unset CARGO_PROFILE_RELEASE_LTO; export CARGO_TARGET_DIR=$R/tgt/$b-$m; [ -f harness/$m/build-blood.sh ] || export CARGO_TARGET_DIR=$R/tgt/$b-workspace CARGO_PROFILE_RELEASE_LTO=off
 build > $R/res/$b-$m.build 2>&1 || { echo "$b $m BUILD FAILED $(tail -2 $R/res/$b-$m.build | tr '\n' ' ')" | tee -a $R/res/ports.txt; continue; }
 (cd harness/$m; VB_REQUIRE_BLOOD=1 cargo test --locked --release --no-fail-fast -- --nocapture --test-threads 3) > $R/res/$b-$m.test 2>&1; r=$?
 echo "$b $m rc=$r lib=$(cat $(find target/m-$m target/blood/libvb_$m.so \( -name '*.a' -o -name '*.so' \) -not -path '*/deps/*' 2>/dev/null | sort | head -1) | sha256sum | cut -c1-16) $(($(date +%s)-s))s $(grep -E '^test result' $R/res/$b-$m.test | awk '{p+=$4;f+=$6;g+=$8} END{print p" passed "f" failed "g" ignored"}'); $(python3 -I $here/../upstream-0.0.23/count.py $R/res/$b-$m.test)" | tee -a $R/res/ports.txt
done
