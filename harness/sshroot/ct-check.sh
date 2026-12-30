#!/bin/sh
# harness/ct/check.sh for this package, with its tools: fails if a branch on a
# secret, or an address made from one, is in a place nobody accepted.
#   harness/sshroot/ct-check.sh <work dir> [--accept] [package dir]
# Four builds: for the default processor and for plain x86-64, each with Blood's
# own LLVM and with clang (BLOOD_RELEASE_CC=clang), all `--emit staticlib`. What
# each may report, and in how many places exactly, is ct-accepted.txt; --accept
# writes it, for someone who has read every place named. The package dir is for
# a copy with a leak put in.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(dirname "$(dirname "$here")")
mkdir -p "$1"; work=$(cd "$1" && pwd); shift
accept=; [ "${1:-}" = --accept ] && { accept=--accept; shift; }
src=$(cd "${1:-"$root/blood/sshroot"}" && pwd)
for build in default x86-64 clang clang-x86-64; do
    d=$work/sshroot-$build; mkdir -p "$d/src" "$d/lib"; cp "$src"/*.blood "$d/src/"
    (case $build in clang*) export BLOOD_RELEASE_CC=clang;; *) unset BLOOD_RELEASE_CC;; esac
     case $build in *x86-64) export BLOOD_CPU=-march=x86-64;; *) unset BLOOD_CPU;; esac
     VR_PKG="$d/src" VR_OUT="$d/lib" "$here/build-blood.sh") >"$d/build.log" 2>&1 || { tail -20 "$d/build.log"; exit 1; }
    (cd "$here"; export VR_BLOOD_LIB_DIR="$d/lib" CARGO_TARGET_DIR="$work/target"
     cargo build --offline --locked --release --bin stackscan) >>"$d/build.log" 2>&1 || { tail -20 "$d/build.log"; exit 1; }
    cp "$work/target/release/stackscan" "$d/stackscan"
    python3 -I "$root/harness/ct/tools/taint.py" "$d/stackscan" blood >"$d/taint.txt"
    sha256sum "$d/lib/"*.a
done
python3 -I "$root/harness/ct/tools/accepted.py" "$here/ct-accepted.txt" "$work/sshroot" $accept
