#!/bin/sh
# lib.sh VULTI CORE OUT.so ABI [CALLS]     the watch's libvulti_ffi.so: UniFFI's symbols over the Blood core.
#   VULTI: a checkout of the app at 3f6bfc16, read only. With APP=<checkout of a later release, v26.9> the library is for that app's Kotlin;
#   it takes CALLS, and stops when one of them or a type of theirs is not the same in both.
#   CORE: a folder of mac/blood-ffi/build.sh for the same target.
#   ABI: arm64-v8a, armeabi-v7a, x86_64 (an emulator), or host (Linux x86-64, for the engine's own tests).  CALLS: wear/calls.txt; without it, every call.
# The layer in C is android/bindings, unchanged; this adds the 32-bit target. With CALLS it leaves out what the watch does not reach (stubs.py)
# and remembers answers that never change (same.c).
# EXPERIMENT. Nothing ships; no cryptographer has read any of it.
set -eu
here=$(cd "$(dirname "$0")" && pwd); bind=$here/../android/bindings
v=$(cd "$1" && pwd) core=$(cd "$2" && pwd); mkdir -p "$(dirname "$3")"; out=$(cd "$(dirname "$3")" && pwd)/$(basename "$3")
abi=$4 calls=${5:-}; kt=$v/bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt
appkt=${APP:-$v}/bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt
[ -n "$calls" ] || [ -z "${APP:-}" ] || { echo "lib: a later app needs CALLS" >&2; exit 2; }
[ -z "$calls" ] || calls=$(cd "$(dirname "$calls")" && pwd)/$(basename "$calls")
w=$out.build; rm -rf "${w:?}"; mkdir -p "$w"
python3 "$bind/generate.py" "$kt" "$w/gen.c" "$core/mac.toml"
# Wear OS 4 is API 33. 16 KiB pages for arm64, as the app's own library has.
case $abi in
    arm64-v8a) cc=aarch64-linux-android33-clang page=16384 ;;
    armeabi-v7a) cc=armv7a-linux-androideabi33-clang page=4096 ;;
    x86_64) cc=x86_64-linux-android33-clang page=16384 ;;       # an emulator's own (release.sh: WEAR_FOR_EMULATOR)
    host) cc= ;;
    *) echo "lib: what is $abi?" >&2; exit 2 ;;
esac
if [ -n "$cc" ]; then B=$(ls -d "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin); CC=$B/$cc NM=$B/llvm-nm STRIP=$B/llvm-strip more="-lm -ldl -Wl,-z,max-page-size=$page"
else CC=clang NM=nm STRIP=strip more="-lm -ldl -lpthread"; fi
absent= extra=
if [ -n "$calls" ]; then python3 "$here/stubs.py" "$kt" "$appkt" "$calls" "$w"; absent="-include $w/absent.h" extra="$w/absent.c $here/same.c"
    for n in func_cosigner_first_id func_cosigner_last_id constructor_keyshare_from_bytes func_enroll_cosigner method_keyshare_device_id method_keyshare_epoch method_keyshare_vault_public_key; do
        echo "#define uniffi_vulti_ffi_fn_$n vw_real_$n"
    done >> "$w/absent.h"
fi
grep -oE 'external fun \w+' "$appkt" | awk '{print $3}' | sort -u > "$w/wanted"
{ echo '{ global:'; sed 's/$/;/' "$w/wanted"; echo 'local: *; };'; } > "$w/map"
flags="-std=c11 -O2 -fPIC -fvisibility=hidden -ffunction-sections -fdata-sections -Wall -Wextra -Werror ${CFLAGS:-} -I$bind -I$w -I$core"
for f in "$bind/vu.c" "$bind/calls.c" "$w/gen.c"; do $CC $flags $absent -c "$f" -o "$w/$(basename "$f" .c).o"; done
for f in $extra; do $CC $flags -c "$f" -o "$w/$(basename "$f" .c).o"; done
$CC -shared -o "$out" "$w"/*.o "$core/libvulti_blood.a" -Wl,--version-script="$w/map" -Wl,--gc-sections -Wl,--no-undefined -Wl,-soname,libvulti_ffi.so $more ${LDFLAGS:-}
$NM -D --defined-only "$out" | awk '{ sub("@.*", "", $NF); print $NF }' | grep -E '^(uniffi|ffi)_' | sort > "$w/exported"
diff "$w/wanted" "$w/exported"
$STRIP --strip-unneeded -o "$w/stripped.so" "$out"
echo "lib: $abi, $(wc -l < "$w/exported" | tr -d ' ') symbols, $(wc -c < "$w/stripped.so" | tr -d ' ') bytes stripped"
