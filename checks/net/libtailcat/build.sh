#!/bin/sh
# The tailcat in Blood as a static library with libtailcat's C interface.
#
#   build.sh FOLDER_OF_TAILCAT_H OUT [--target ios-arm64 ...] [--clang]
#
#   OUT/tailcat_judge.h  one function more, which iOS needs
#   OUT/libtailcat.a   tc_* as tailcat.h has them; Blood's runtime under tcbrt_, so that it links beside another Blood library
#
# tailcat.h is not kept here: give the folder of the app's own copy. Needs blood 0.0.23 (upstream's or the fork). On macOS: MACOSX_DEPLOYMENT_TARGET, 14.4 unless set (Blood ignores less). CC and AR, if not cc and ar.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
[ $# -ge 2 ] || { echo "usage: build.sh FOLDER_OF_TAILCAT_H OUT [--target T] [--clang]" >&2; exit 2; }
h=$(cd "$1" && pwd); [ -f "$h/tailcat.h" ] || { echo "build: no tailcat.h in $1" >&2; exit 2; }
mkdir -p "$2"; out=$(cd "$2" && pwd); shift 2
target=
while [ $# -gt 0 ]; do case $1 in
    --target) target=$2; shift 2 ;;
    --clang) export BLOOD_RELEASE_CC=clang; shift ;;
    *) echo "build: what is $1?" >&2; exit 2 ;;
esac; done
export MACOSX_DEPLOYMENT_TARGET=${MACOSX_DEPLOYMENT_TARGET:-14.4}
case "$(blood --version)" in "blood 0.0.23"[\ -]*|"blood 0.0.23") ;; *) echo "build: needs blood 0.0.23" >&2; exit 1 ;; esac
"$here/../tailcat/stage.sh" "$out/ws"
# Upstream's `cbor` at v0.0.23, by the hash in package.lock; from GitHub unless they are here.
[ "${BLOOD_OFFLINE:-0}" = 1 ] || (cd "$out/ws" && blood pkg fetch)
rm -f "$out/libtailcat.a" "$out/tc.o"
(cd "$out/ws" && blood --db "$out/db" build blood/net/libtailcat --release --emit staticlib ${target:+--target $target} \
    --rt-prefix tcbrt --emit-header "$out/raw.h" -o "$out/libtailcat.a")
${CC:-cc} ${CFLAGS:-} -O2 -fPIC -Wall -Wextra -Werror -I"$h" -c "$out/ws/blood/net/libtailcat/tc.c" -o "$out/tc.o"
${AR:-ar} rs "$out/libtailcat.a" "$out/tc.o" 2>/dev/null
cp "$out/ws/blood/net/libtailcat/tailcat_judge.h" "$out/"
# Every function of the two headers, and no other tc_ one.
grep -ohE '\btc_[a-z_]+\(' "$h/tailcat.h" "$out/tailcat_judge.h" | tr -d '(' | sort -u > "$out/declared"
nm "$out/libtailcat.a" 2>/dev/null | awk '$2 == "T" { sub(/^_/, "", $3); if ($3 ~ /^tc_/) print $3 }' | sort -u > "$out/exported"
diff "$out/declared" "$out/exported"
echo "build: $(wc -l < "$out/exported" | tr -d ' ') functions, $(wc -c < "$out/libtailcat.a" | tr -d ' ') bytes"
