#!/bin/sh
# The Mac app's Blood library: the ports the first slice needs and mac.blood.
#
#   mac/blood-ffi/build.sh [--target T] [--clang] [--edit 'sed script' file | --patch file] [-o folder]
#
#   <folder>/libvulti_blood.a   static library, runtime names under vulti_blood_
#   <folder>/vb_mac.h           the C header, from mac.toml
#
# One package made of the ports' files side by side, as scripts/build-apple.sh
# does and says why. The ports' sources are copied, never changed, and must be
# as committed; their own seams are left out. --edit changes a file of the copy
# (genpass/genpass.blood ...) and --patch, once or more, applies an offer: for the tests alone.
# On macOS: MACOSX_DEPLOYMENT_TARGET, 14.0 unless set. Never run there.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd)
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
export MACOSX_DEPLOYMENT_TARGET=${MACOSX_DEPLOYMENT_TARGET:-14.0}
modules="genpass totp usage health" out=$root/target/mac target= edit= file= patch=
while [ $# -gt 0 ]; do case $1 in
    --target) target=$2; shift 2 ;;
    --clang) export BLOOD_RELEASE_CC=clang; shift ;;
    --edit) edit=$2 file=$3; shift 3 ;;
    --patch) patch="$patch $(cd "$(dirname "$2")" && pwd)/$(basename "$2")"; shift 2 ;;
    -o) out=$2; shift 2 ;;
    *) echo "build: what is $1?" >&2; exit 2 ;;
esac; done
case "$(blood --version)" in "blood 0.0.22 "*) ;; *) echo "build: needs blood 0.0.22" >&2; exit 1 ;; esac
for m in $modules; do
    git -C "$root" diff --quiet HEAD -- "blood/$m" || { echo "build: blood/$m is not as committed" >&2; exit 1; }
done
mkdir -p "$out"; out=$(cd "$out" && pwd)
rm -rf "${out:?}/src/vulti_mac"
pkg=$out/src/vulti_mac
mkdir -p "$pkg/mac"
for m in $modules; do
    mkdir "$pkg/$m"
    for f in "$root/blood/$m"/*.blood; do
        case $f in *_tests.blood|*/package.blood|*/seam.blood) ;; *) cp "$f" "$pkg/$m/" ;; esac
    done
done
cp "$here/mac.blood" "$pkg/mac/"
if [ -n "$edit" ]; then
    cp "$pkg/$file" "$out/before"; sed "$edit" "$out/before" > "$pkg/$file"
    ! cmp -s "$out/before" "$pkg/$file" || { echo "build: the edit changed nothing" >&2; exit 1; }
fi
for p in $patch; do patch -s -d "$pkg" -p2 < "$p"; done
printf 'Package {\n    name: "vulti_mac"\n    version: "0.1.0"\n    caps: [.Random]\n    ffi: Ffi { symbols: ["vb_mac_*"] }\n}\n' > "$pkg/package.blood"
echo "namespace vulti_mac" > "$pkg/vulti_mac.blood"
(cd "$pkg" && blood check && blood build vulti_mac --release --emit staticlib ${target:+--target $target} \
    --rt-prefix vulti_blood --emit-header "$out/vulti_blood_raw.h" -o "$out/libvulti_blood.a")
"$root/bindgen/vbgen" c "$here/mac.toml" -o "$out" > /dev/null
"$root/bindgen/vbgen" check "$here/mac.toml" "$out/vb_mac.h"
# The library's functions are the header's, and no others.
names() { grep -oE 'vb_mac_[a-z0-9_]+' | sort -u; }
grep -oE 'vb_mac_[a-z0-9_]+\(' "$out/vb_mac.h" | names > "$out/declared"
nm "$out/libvulti_blood.a" 2>/dev/null | grep ' T ' | names > "$out/exported"
diff "$out/declared" "$out/exported"
echo "built $(wc -l < "$out/exported" | tr -d ' ') functions, $(wc -c < "$out/libvulti_blood.a" | tr -d ' ') bytes, sha256 $(cat "$out/libvulti_blood.a" | { sha256sum 2>/dev/null || shasum -a 256; } | cut -c1-16)"
