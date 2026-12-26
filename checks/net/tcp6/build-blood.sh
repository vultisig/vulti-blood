#!/bin/sh
# Builds blood/net/tcp6 (release): build-blood.sh OUT libllvm|clang [PACKAGE FOLDER] makes OUT/tcp6, the program, and
# OUT/lib, a link to a folder named after what is in it with libvt_tcp6.a: cgo does not see that a library changed.
# `blood` is the one on PATH (reports/fork/upstream-0.0.23/use.sh). Each OUT has a database and a cache of its own:
# a shared cache can give one back end the other's objects.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1/cache"; out=$(cd "$1" && pwd)
export BLOOD_RELEASE_CC=$2 BLOOD_CACHE_DIR=$out/cache BLOOD_JOBS=${BLOOD_JOBS:-2}
cd "${3:-$here/../../../blood/net/tcp6}"
blood --db "$out/db" build tcp6.tool.main --release -o "$out/tcp6"
blood --db "$out/db" build tcp6 --release --emit staticlib -o "$out/libvt_tcp6.a"
d=$out/$(sha256sum "$out/libvt_tcp6.a" | cut -c1-16)
mkdir -p "$d"; mv "$out/libvt_tcp6.a" "$d/"; ln -sfn "$d" "$out/lib"
