#!/bin/sh
# Builds the fuzzer of the packages in the place of others': checks/fuzz/pkg/build.sh [--asan] -> target/fuzz/pkg. FZ_EDIT, FZ_FILE: a broken copy.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); out=${FZ_OUT:-$root/target/fuzz}; name=pkg san=
[ "${1:-}" != --asan ] || { name=pkg-asan; san=address,; export FZ_FLAGS="-mllvm -asan-globals=0"; }
export PATH="$PATH:$HOME/.blood/bin" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_CC="$here/../fzclang" BLOOD_CACHE_DIR=${BLOOD_CACHE_DIR:-$HOME/.cache/vb-fuzz-pkg}
stage=$out/$name-stage; rm -rf "${stage:?}"; mkdir -p "$stage"; cp -r "$root/blood/pkg_zxing" "$root/blood/pkg_ocr" "$stage/"
[ -z "${FZ_EDIT:-}" ] || { cp "$stage/$FZ_FILE" "$stage/before"; sed -i "$FZ_EDIT" "$stage/$FZ_FILE"; ! cmp -s "$stage/before" "$stage/$FZ_FILE" || { echo "the edit changed nothing"; exit 1; }; }
for p in zxing:zx ocr:ocr; do (cd "$stage/pkg_${p%:*}" && blood build "${p%:*}" --release --emit staticlib ${san:+--asan} --rt-prefix "fz_${p#*:}" -o "$out/$name-${p%:*}.a") > "$out/$name.log" 2>&1 || { head -40 "$out/$name.log"; exit 1; }; done
clang -O2 -g -fsanitize=${san}fuzzer "$here/pkg.c" "$out/$name-zxing.a" "$out/$name-ocr.a" -o "$out/$name" -lm -lpthread -ldl
echo "built $out/$name"
