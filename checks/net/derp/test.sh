#!/bin/sh
# The two packages' own tests: debug, then release with each back end.
#   test.sh OUT [blood/net]
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; out=$(cd "$1" && pwd)
"$here/stage.sh" "$out/w" ${2:+"$2"}
cd "$out/w"
one() {
    BLOOD_CACHE_DIR=$out/cache-$1 blood --db "$out/db-$1" test $2 . >"$out/$1.txt" 2>&1 || r=1
    echo "$1: $(tail -1 "$out/$1.txt")"
}
r=0
one debug ""
[ -n "${VN_DEBUG_ONLY:-}" ] && exit $r
BLOOD_RELEASE_CC=libllvm one libllvm --release
BLOOD_RELEASE_CC=clang one clang --release
exit $r
