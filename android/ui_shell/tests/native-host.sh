#!/bin/sh
# Cross-compile the actual Android host files, without linking an app.
set -eu
phone=${1:?phone workspace}
wear=${2:?Wear preview workspace}
ndk=${ANDROID_NDK_HOME:?NDK path}
host=${NDK_HOST_TAG:-linux-x86_64}
llvm=$ndk/toolchains/llvm/prebuilt/$host
cc=${ANDROID_CLANG:-$llvm/bin/clang}
test -x "$cc" && test -f "$llvm/sysroot/usr/include/jni.h" || { echo 'Need Clang and NDK headers' >&2; exit 1; }
out=$(mktemp -d "${3:-${TMPDIR:-/tmp}}/android-host.XXXXXXXX")
trap 'rm -rf "$out"' EXIT
compile_host() {
    root=$1
    api=$2
    expected=$3
    n=0
    for source in $(grep -oE 'android/[a-zA-Z0-9_/]+\.c"' "$root/package.blood" | tr -d '"'); do
        n=$((n+1))
        "$cc" --target="aarch64-linux-android$api" --sysroot="$llvm/sysroot" \
            -std=c23 -DBLOOD_ANDROID_VIEW -fPIC -O2 -I"$root/android" \
            -c "$root/$source" -o "$out/$api-$n.o"
    done
    test "$n" -eq "$expected" || { echo "Unexpected host source count $n" >&2; exit 1; }
    printf 'Compiled %d arm64 Android API %d host objects\n' "$n" "$api"
}
compile_host "$phone/app" 31 6
compile_host "$wear/preview" 28 5
