#!/bin/sh
# link.sh OUT.so 'exports, space between' ARCHIVE.a ...: one Android arm64 library of Blood archives.
# Only the named functions are exported; what they do not reach is left out. API 31, 16 KiB pages: as the app.
set -eu
B=$(ls -d "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin)
out=$1 names=$2; shift 2
{ echo '{ global:'; for n in $names; do echo "$n;"; done; echo 'local: *; };'; } > "$out.map"
u=; for n in $names; do case $n in *\**) ;; *) u="$u -Wl,-u,$n" ;; esac; done
"$B/aarch64-linux-android31-clang" -shared -o "$out" $u "$@" -Wl,--version-script="$out.map" -Wl,--gc-sections \
    -Wl,-z,max-page-size=16384 -Wl,--no-undefined -Wl,-soname,"$(basename "$out")" -Wl,--build-id ${LDX:-} -lm -ldl
"$B/llvm-nm" -D --defined-only "$out" | awk '$2 == "T"' | wc -l
