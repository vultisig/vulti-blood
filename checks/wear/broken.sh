#!/bin/sh
# broken.sh ABI TARGET WORK CASES     broken copies of the core for the ABI: each must be caught by the library's cases (CASES/<part>1) under QEMU.
# Of mac/blood-ffi/broken, the first line of each function named here; all 34 of the watch's functions were caught on Linux (reports/watch/linux.md).
set -eu
here=$(cd "$(dirname "$0")" && pwd); ffi=$here/../../mac/blood-ffi; abi=$1 target=$2; mkdir -p "$3"; w=$(cd "$3" && pwd) cases=$4 bad=0
case $abi in arm64-v8a) cc=aarch64-linux-android33-clang ;; armeabi-v7a) cc=armv7a-linux-androideabi33-clang ;; esac
cc=$(ls "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin/$cc)
for x in cosign:cosign_unlock pairing:secure_session_open key:key_share_to_bytes; do
    p=${x%%:*} fn=${x#*:}; line=$(grep -m1 "^$fn|" "$ffi/broken/$p.txt"); rest=${line#*|}; d=$w/$fn
    "$ffi/build.sh" --with "$here/../../android/core" --target "$target" --edit "${rest#*|}" "${rest%%|*}" -o "$d" > "$d.log" 2>&1 || { echo "NOT BUILT $fn"; tail -3 "$d.log"; bad=1; continue; }
    "$cc" -O2 -I"$d" "$ffi/test.c" "$d/libvulti_blood.a" -o "$d/test" -lm -ldl
    $QEMU "$d/test" < "$cases/${p}1" > "$d/out" 2>/dev/null || true
    n=$(awk -v f="$fn" '$1 == f && NF == 7 { print $6 + $7 }' "$d/out"); [ "${n:-0}" -gt 0 ] && echo "caught $fn: $n cases wrong" || { echo "MISSED $fn"; bad=1; }
    rm -rf "$d"
done
exit $bad
