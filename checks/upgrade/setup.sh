#!/bin/sh
# setup.sh <work folder>: the released versions, 3f6bfc16 and the Blood core, all from source. About 30 minutes on 4 cores, 12 GB. Nothing is installed.
# Needs: a JDK 17, kotlinc 2.4.21 and JNA 5.17.0 (/opt/vt here), cargo, cc, Blood 0.0.22 or the fork's 0.0.23.
# VULTI: a clone of github.com/vultisig/vulti with its tags; read only, it is cloned here if not said.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); mkdir -p "$1"; w=$(cd "$1" && pwd)
[ ! -f /opt/vt/env.sh ] || . /opt/vt/env.sh
VULTI=${VULTI:-$w/vulti}; [ -d "$VULTI" ] || GIT_LFS_SKIP_SMUDGE=1 git clone -q https://github.com/vultisig/vulti "$VULTI"
mkdir -p "$w/jars/shared" "$w/lib"
# ZXing reads the codes the Blood app shows (reach.py).
z=$w/lib/zxing-core-3.5.3.jar; [ -f "$z" ] || curl -fsSL -o "$z" https://repo1.maven.org/maven2/com/google/zxing/core/3.5.3/core-3.5.3.jar
echo "8d8064c1636fdaef7189dd9055c7d59950a8940a12f2293956446ec3c109fd82  $z" | sha256sum -c > /dev/null
javac -d "$w/jars/shared" "$here/Side.java" "$here/Net.java"
cc -O2 -Wall -Wextra -shared -fPIC "$here/clock.c" -o "$w/clock.so" -ldl
for v in v26.6 v26.7 v26.8 v26.9 pin; do
    rev=$v; [ $v != pin ] || rev=3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8
    [ -d "$w/$v" ] || git -C "$VULTI" worktree add -q --detach "$w/$v" $rev
    (cd "$w/$v" && CARGO_TARGET_DIR="$w/target-$v" cargo build -q --release --locked -p vulti-ffi)
    mkdir -p "$w/cores/$v"; ln -sfn "$w/target-$v/release/libvulti_ffi.so" "$w/cores/$v/lib$v.so"
    [ -f "$w/jars/$v.jar" ] || "$here/jar.sh" engine "$w/$v" "$w/jars/$v.jar"
done
VB_ROOT=$root "$root/mac/blood-ffi/build.sh" --with "$root/android/core" -o "$w/blood/core"
"$root/android/bindings/build.sh" "$w/pin" "$w/blood/core" "$w/blood/libvulti_ffi.so"
mkdir -p "$w/cores/blood"; ln -sfn "$w/blood/libvulti_ffi.so" "$w/cores/blood/libblood.so"
"$here/build.sh" "$w"
sha256sum "$w"/target-*/release/libvulti_ffi.so "$w/blood/libvulti_ffi.so"
