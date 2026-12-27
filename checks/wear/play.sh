#!/bin/sh
# play.sh build ABI OUT VULTI            OUT/replay and OUT/random.so: android/checks/replay.c for the ABI (host too), with a clock round each call
# play.sh run ABI OUT LIBRARY RECORD     plays RECORD (engine.sh with TWIN_RECORD) to the library: each call's answer against what the Rust said.
#   QEMU: the emulator and its -L; COUNT=clock.so beside it: times are instructions (count/). ONLY=calls.txt: wrong answers of other calls are
#   counted apart, for the watch's library refuses those.
# Prints name, calls, wrong, mean time for each call, then the sum. TESTS ONLY.
set -eu
here=$(cd "$(dirname "$0")" && pwd); from=$here/../../android; what=$1 abi=$2; mkdir -p "$3"; out=$(cd "$3" && pwd)
if [ "$what" = build ]; then
    case $abi in host) CC=clang ;; arm64-v8a) CC=$(ls "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin/aarch64-linux-android33-clang) ;;
        armeabi-v7a) CC=$(ls "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin/armv7a-linux-androideabi33-clang) ;; esac
    python3 "$from/bindings/generate.py" "$4/bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt" "$out/twin_gen.c" --twin
    python3 - "$from/checks/replay.c" "$out/replay.c" <<'P'
import sys
s = open(sys.argv[1]).read()
def put(was, now):
    global s
    assert s.count(was) == 1, was
    s = s.replace(was, now)
# Where a long has 32 bits the time is kept in hundreds: `run` puts that right.
put("Arg got = t->go(t->b, g, &st);", "long at = tick(); Arg got = t->go(t->b, g, &st); atomic_fetch_add(&t->ns_b, (long)((unsigned long)tick() - (unsigned long)at));")
put("atomic_init(&app.refs, 1L << 40)", "atomic_init(&app.refs, 1L << 30)")     # a long has 32 bits on armeabi-v7a
put("int main(int n, char **v) {", "#include <time.h>\nstatic long tick(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); if (sizeof(long) == 4) return (long)((unsigned long)t.tv_sec * 10000000ul + (unsigned long)t.tv_nsec / 100); return (long)t.tv_sec * 1000000000L + t.tv_nsec; }\nint main(int n, char **v) {")
open(sys.argv[2], "w").write(s)
P
    $CC -std=gnu11 -O2 -rdynamic -Wno-misleading-indentation -I"$from/checks" "$out/replay.c" "$out/twin_gen.c" -o "$out/replay" -ldl
    $CC -std=gnu11 -O2 -fPIC -shared -o "$out/random.so" "$from/checks/random.c" -ldl
    exit
fi
lib=$4 rec=$5 say=$out/said.$$; rm -f "$say"
if [ "$abi" = host ]; then TWIN_OUT=$say LD_PRELOAD=$out/random.so "$out/replay" "$lib" "$rec" > "$say.log" 2>&1 || r=$?
else $QEMU -E TWIN_OUT="$say" -E LD_PRELOAD="$out/random.so${COUNT:+:$COUNT}" "$out/replay" "$lib" "$rec" > "$say.log" 2>&1 || r=$?; fi
grep '^replay:' "$say.log" || { echo "play: stopped with ${r:-0}"; tail -3 "$say.log"; }
grep -vh '^WRONG' "$say" | awk -F'\t' -v unit="$([ $abi = armeabi-v7a ] && echo 100 || echo 1)" -v only="${ONLY:-}" 'BEGIN { while (only != "" && (getline l < only) > 0) mine["uniffi_vulti_ffi_fn_" l] = 1 }
    NF >= 6 { m = only == "" || ($1 in mine); n = $1; sub("uniffi_vulti_ffi_fn_", "", n); if (m) { printf "%-44s %7d %6d %12.2f\n", n, $2, $4, $6 * unit; c += $2; w += $4; k++ } else { oc += $2; ow += $4 } }
    END { printf "%d calls of %d functions, %d WRONG", c, k, w; if (only != "") printf "; other functions: %d calls, %d not as the Rust", oc, ow; print "" }'
rm -f "$say" "$say.log"
