#!/bin/sh
# run.sh OUT libllvm|clang [WIREGUARD FOLDER]: builds ct.c with the Blood, then valgrind's
# list of branches and addresses that depend on a secret, and the search for what is left.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1/ws-ct"; out=$(cd "$1" && pwd)
"$here/../stage.sh" "$out/ws-ct" ${3:-}
export BLOOD_RELEASE_CC=$2 BLOOD_CACHE_DIR="${VN_CACHE:-$out/cache-ct-$2}"
mkdir -p "$BLOOD_CACHE_DIR"
(cd "$out/ws-ct" && blood --db "$out/db-ct-$2" build wgct --release --emit staticlib -o "$out/libwgct-$2.a")
cc -O1 -g -o "$out/ct-$2" "$here/ct.c" "$out/libwgct-$2.a" -lm -lpthread -ldl
"$out/ct-$2" residue || echo "SECRETS LEFT"
[ -n "${NO_TAINT:-}" ] && exit 0
valgrind -q --error-limit=no --track-origins=no --num-callers=12 "$out/ct-$2" taint >"$out/taint-$2.txt" 2>&1 || true
python3 -I "$here/taint.py" "$out/taint-$2.txt" "$out/ct-$2"
