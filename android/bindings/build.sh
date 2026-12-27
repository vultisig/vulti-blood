#!/bin/sh
# build.sh VULTI CORE OUT.so [--android]     UniFFI's libvulti_ffi over a Blood core.
# VULTI: a checkout of the app at 3f6bfc16, read only. CORE: a folder mac/blood-ffi/build.sh has made, for the same machine.
# EXPERIMENT. Nothing ships; no cryptographer has read any of it.
set -eu
here=$(cd "$(dirname "$0")" && pwd); v=$(cd "$1" && pwd) core=$(cd "$2" && pwd); mkdir -p "$(dirname "$3")"; out=$(cd "$(dirname "$3")" && pwd)/$(basename "$3")
w=$out.build; rm -rf "$w"; mkdir -p "$w"
python3 "$here/generate.py" "$v/bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt" "$w/gen.c" "$core/mac.toml"
if [ "${4:-}" = --android ]; then
    B=$(ls -d "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin); CC="$B/aarch64-linux-android31-clang" NM=$B/llvm-nm STRIP=$B/llvm-strip more="-lm -ldl -Wl,-z,max-page-size=16384"
else CC=${CC:-clang} NM=nm STRIP=strip more="-lm -ldl -lpthread"; fi
grep -oE 'external fun \w+' "$v/bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt" | awk '{print $3}' | sort -u > "$w/wanted"
{ echo '{ global:'; sed 's/$/;/' "$w/wanted"; echo 'local: *; };'; } > "$w/map"
for f in "$here/vu.c" "$here/calls.c" "$w/gen.c"; do
    $CC -std=c11 -O2 -fPIC -fvisibility=hidden -ffunction-sections -Wall -Wextra -Werror ${CFLAGS:-} -I"$here" -I"$w" -I"$core" -c "$f" -o "$w/$(basename "$f" .c).o"
done
$CC -shared -o "$out" "$w"/*.o "$core/libvulti_blood.a" -Wl,--version-script="$w/map" -Wl,--gc-sections -Wl,--no-undefined -Wl,-soname,libvulti_ffi.so $more ${LDFLAGS:-}
$NM -D --defined-only "$out" | awk '{ sub("@.*", "", $NF); print $NF }' | grep -E '^(uniffi|ffi)_' | sort > "$w/exported"
diff "$w/wanted" "$w/exported"
$STRIP --strip-unneeded -o "$w/stripped.so" "$out"
echo "build: $(wc -l < "$w/exported" | tr -d ' ') symbols, $(wc -c < "$w/stripped.so" | tr -d ' ') bytes stripped"
