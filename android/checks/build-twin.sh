#!/bin/sh
# build-twin.sh VULTI OUT [--android]    OUT/libvulti_ffi.so, which asks both cores, and OUT/random.so. TESTS ONLY.
set -eu
here=$(cd "$(dirname "$0")" && pwd); v=$1; mkdir -p "$2"; out=$(cd "$2" && pwd); CC=clang
[ "${3:-}" != --android ] || CC=$(ls "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin/aarch64-linux-android31-clang)
python3 "$here/../bindings/generate.py" "$v/bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt" "$out/twin_gen.c" --twin
$CC -std=gnu11 -O2 -g -fPIC -fvisibility=hidden -Wall -Wextra -Werror -Wno-misleading-indentation -I"$here" -shared -o "$out/libvulti_ffi.so" "$here/twin.c" "$out/twin_gen.c" -ldl -lpthread
$CC -std=gnu11 -O2 -fPIC -Wall -Wextra -Werror -shared -o "$out/random.so" "$here/random.c" -ldl
