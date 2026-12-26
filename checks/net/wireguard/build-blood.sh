#!/bin/sh
# Builds peer/ (release) as a program: build-blood.sh OUT libllvm|clang [WIREGUARD FOLDER].
# `blood` is the one on PATH (reports/fork/upstream-0.0.23/use.sh). Each back
# end has a store and a cache of its own: in a shared cache clang is handed
# the other's objects.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1/ws"; out=$(cd "$1" && pwd)
"$here/stage.sh" "$out/ws" ${3:-}
export BLOOD_RELEASE_CC=$2 BLOOD_CACHE_DIR="${VN_CACHE:-$out/cache-$2}"
mkdir -p "$BLOOD_CACHE_DIR"
cd "$out/ws" && blood --db "$out/db-$2" build wgpeer.main --release -o "$out/wgpeer-$2"
