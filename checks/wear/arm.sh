#!/bin/sh
# arm.sh ABI CORE OUT [--edit 'sed script' file]     the programs of the check for one ABI, linked to a Blood core made for it:
#   OUT/test            mac/blood-ffi/test.c: the library's cases, whose answers vulti-ffi gave
#   OUT/watch-talk      checks/watch/talk: phone and second device on vulti-ffi, the watch on Blood, and on vulti-ffi beside it.
#                       Both cores are of this ABI and in one program, so a difference of the Rust between 32 and 64 bits would show too.
#   OUT/libwatch_core.so
# ABI: arm64-v8a, armeabi-v7a. CORE: a folder of mac/blood-ffi/build.sh. Needs ANDROID_NDK_HOME and Rust's target for the ABI.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); abi=$1; core=$(cd "$2" && pwd); mkdir -p "$3"; out=$(cd "$3" && pwd)
B=$(ls -d "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin)
case $abi in
    arm64-v8a) triple=aarch64-linux-android cc=$B/aarch64-linux-android33-clang env=AARCH64_LINUX_ANDROID ;;
    armeabi-v7a) triple=armv7-linux-androideabi cc=$B/armv7a-linux-androideabi33-clang env=ARMV7_LINUX_ANDROIDEABI ;;
    *) echo "arm: what is $abi?" >&2; exit 2 ;;
esac
"$cc" -O2 -I"$core" "$root/mac/blood-ffi/test.c" "$core/libvulti_blood.a" -o "$out/test" -lm -ldl
"$cc" -O2 -shared -fPIC -I"$core" "$root/mac/differential/speed/shim.c" -Wl,-u,vulti_blood_thread_enter -Wl,-u,vulti_blood_last_trap_code \
    "$core/libvulti_blood.a" -o "$out/libwatch_core.so" -lm -ldl
export "CARGO_TARGET_${env}_LINKER=$cc" "CC_$(echo $triple | tr - _)=$cc" "AR_$(echo $triple | tr - _)=$B/llvm-ar"
WATCH_LIB=$out CARGO_TARGET_DIR=$root/target/wear-talk cargo build --release --locked --target "$triple" --manifest-path "$root/checks/watch/talk/Cargo.toml" > "$out/cargo.log" 2>&1 || { tail -30 "$out/cargo.log"; exit 1; }
cp "$root/target/wear-talk/$triple/release/watch-talk" "$out/"
