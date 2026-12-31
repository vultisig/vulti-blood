#!/bin/sh
# The tailcat in Blood as a static library with libtailcat's C interface.
#
#   build.sh FOLDER_OF_TAILCAT_H OUT [--target ios-arm64 ...] [--clang] [--test-roots]
#
#   OUT/tailcat_judge.h  one function more, which iOS needs
#   OUT/CTailcatNearest/  one more (tailcat_nearest.h) with a module map: copied beside the app's tailcat.h, Swift can `import CTailcatNearest`
#   OUT/libtailcat.a   tc_* as tailcat.h has them; Blood's runtime under tcbrt_, so that it links beside another Blood library
#   OUT/allow-test-roots.o  with --test-roots alone. Such a library trusts the file SSL_CERT_FILE names, on macOS too, and does not link
#                      without this object: for tests with a relay of one's own, never for an app that is given to anyone
#
# tailcat.h is not kept here: give the folder of the app's own copy. Needs blood 0.0.23, or 0.0.27 with BLOOD_SRC (../tailcat/stage.sh). On macOS: MACOSX_DEPLOYMENT_TARGET, 14.4 unless set (Blood ignores less). CC and AR, if not cc and ar.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
[ $# -ge 2 ] || { echo "usage: build.sh FOLDER_OF_TAILCAT_H OUT [--target T] [--clang] [--test-roots]" >&2; exit 2; }
h=$(cd "$1" && pwd); [ -f "$h/tailcat.h" ] || { echo "build: no tailcat.h in $1" >&2; exit 2; }
mkdir -p "$2"; out=$(cd "$2" && pwd); shift 2
target= tests=
while [ $# -gt 0 ]; do case $1 in
    --target) target=$2; shift 2 ;;
    --test-roots) tests=-DTC_TEST_ROOTS; shift ;;
    --clang) export BLOOD_RELEASE_CC=clang; shift ;;
    *) echo "build: what is $1?" >&2; exit 2 ;;
esac; done
export MACOSX_DEPLOYMENT_TARGET=${MACOSX_DEPLOYMENT_TARGET:-14.4}
case "$(blood --version)" in "blood 0.0.23"*|"blood 0.0.27"*) ;; *) echo "build: needs blood 0.0.23 or, with BLOOD_SRC, 0.0.27" >&2; exit 1 ;; esac
"$here/../tailcat/stage.sh" "$out/ws"
# Upstream's `cbor` at v0.0.23, by the hash in package.lock; from GitHub unless they are here.
[ "${BLOOD_OFFLINE:-0}" = 1 ] || (cd "$out/ws" && blood pkg fetch)
rm -f "$out/libtailcat.a" "$out/tc.o" "$out/allow-test-roots.o"
(cd "$out/ws" && blood --db "$out/db" build blood/net/libtailcat --release --emit staticlib ${target:+--target $target} \
    --rt-prefix tcbrt --emit-header "$out/raw.h" -o "$out/libtailcat.a")
${CC:-cc} ${CFLAGS:-} $tests -O2 -fPIC -Wall -Wextra -Werror -I"$h" -c "$out/ws/blood/net/libtailcat/tc.c" -o "$out/tc.o"
${AR:-ar} rs "$out/libtailcat.a" "$out/tc.o" 2>/dev/null
[ -z "$tests" ] || { echo 'extern const int tailcat_built_for_tests_link_allow_test_roots_o_or_use_the_release_build; const int tailcat_built_for_tests_link_allow_test_roots_o_or_use_the_release_build = 1;' |
    ${CC:-cc} ${CFLAGS:-} -fPIC -xc -c - -o "$out/allow-test-roots.o"; echo "build: FOR TESTS ONLY: trusts SSL_CERT_FILE"; }
cp "$out/ws/blood/net/libtailcat/tailcat_judge.h" "$out/"
mkdir -p "$out/CTailcatNearest"; cp "$out/ws/blood/net/libtailcat/tailcat_nearest.h" "$out/CTailcatNearest/"
printf 'module CTailcatNearest {\n    header "tailcat_nearest.h"\n    export *\n}\n' > "$out/CTailcatNearest/module.modulemap"
# Every function of the three headers, and no other tc_ one.
grep -ohE '\btc_[a-z_]+\(' "$h/tailcat.h" "$out/tailcat_judge.h" "$out/CTailcatNearest/tailcat_nearest.h" | tr -d '(' | sort -u > "$out/declared"
nm "$out/libtailcat.a" 2>/dev/null | awk '$2 == "T" { sub(/^_/, "", $3); if ($3 ~ /^tc_/) print $3 }' | sort -u > "$out/exported"
diff "$out/declared" "$out/exported"
echo "build: $(wc -l < "$out/exported" | tr -d ' ') functions, $(wc -c < "$out/libtailcat.a" | tr -d ' ') bytes"
