#!/bin/sh
# Builds blood/net/bonjour (release) as the static library the harness links:
# build-blood.sh OUT [PACKAGE FOLDER]. `blood` is the one on PATH
# (reports/fork/upstream-0.0.23/use.sh). VN_BACK_END=clang: through clang.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1"; out=$(cd "$1" && pwd)
src=${2:-$here/../../../blood/net/bonjour}
export BLOOD_RELEASE_CC=libllvm
[ "${VN_BACK_END:-builtin}" = clang ] && BLOOD_RELEASE_CC=clang
# A cache of its own for each back end: a shared one can hand clang the other's objects.
export BLOOD_CACHE_DIR=$out/cache
cd "$src" && blood --db "$out/db" build bonjour --release --emit staticlib -o "$out/libvn_bonjour.a"
