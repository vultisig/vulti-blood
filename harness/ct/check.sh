#!/bin/sh
# Fails if a branch on a secret, or an address made from one, is in a place of
# a port that nobody accepted: the test that a mask or a carry hidden from the
# optimiser (`black_box`) has not become a branch again.
#   harness/ct/check.sh <keys|mlkem|mldsa|frost|p256|p384> <work dir> [--accept] [package dir]
# Four builds: for the default processor and for plain x86-64, each with Blood's
# own LLVM and with clang (BLOOD_RELEASE_CC=clang). What each may report, and in
# how many places exactly, is accepted/<port>.txt; --accept writes it, for someone who
# has read every place named. The package dir is for a copy with a leak put in.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(dirname "$(dirname "$here")")
port=$1; mkdir -p "$2"; work=$(cd "$2" && pwd); shift 2
accept=; [ "${1:-}" = --accept ] && { accept=--accept; shift; }
PATH="$PATH:$HOME/.blood/bin"; export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's
case $port in p256) l=vp_p256;; p384) l=vq_p384;; mlkem) l=vb_mlkem;; mldsa) l=vd_mldsa;; frost) l=vf_frost;; keys) l=vk_keys_test;; esac
if [ $port = keys ]; then
    sh "$root/harness/keys/build-blood.sh" >"$work/keys-build.log" 2>&1 || { tail -5 "$work/keys-build.log"; exit 1; }
    src=${1:-"$root/target/m-keys/pkg-testmode"}
else src=${1:-"$root/blood/$port"}; fi
src=$(cd "$src" && pwd)
for build in default x86-64 clang clang-x86-64; do
    d=$work/$port-$build; mkdir -p "$d/src" "$d/lib"; cp "$src"/*.blood "$d/src/"
    (cd "$d/src"
     case $build in clang*) export BLOOD_RELEASE_CC=clang;; *) unset BLOOD_RELEASE_CC;; esac
     case $build in *x86-64) export BLOOD_CPU=-march=x86-64;; *) unset BLOOD_CPU;; esac
     blood build "$port" --release --emit staticlib -o "$d/lib/lib$l.a") >"$d/build.log" 2>&1 || { tail -20 "$d/build.log"; exit 1; }
    (cd "$here"; lib=$d/lib
     export VK_BLOOD_LIB_DIR="$lib" VB_MLKEM_LIB_DIR="$lib" VD_BLOOD_LIB_DIR="$lib" VF_BLOOD_LIB_DIR="$lib" VP_BLOOD_LIB_DIR="$lib" VQ_BLOOD_LIB_DIR="$lib" CARGO_TARGET_DIR="$work/target"
     cargo build --offline --locked --release --features "$port") >>"$d/build.log" 2>&1 || { tail -20 "$d/build.log"; exit 1; }
    cp "$work/target/release/vct" "$d/vct"
    python3 -I "$here/tools/taint.py" "$d/vct" blood >"$d/taint.txt"
done
python3 -I "$here/tools/accepted.py" "$here/accepted/$port.txt" "$work/$port" $accept
