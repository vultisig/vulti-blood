#!/bin/sh
# Builds the Blood modules as one static library for the Mac app, and the
# Swift bindings over it.
#
#   scripts/build-apple.sh [--into <vulti checkout>] [module ...]
#
#   target/apple/libvulti_blood.a   arm64, macOS 14.0 and later
#   target/apple/bindings/          Vb<Module>.swift, VBRuntime.swift, CVb<Module>/
#
# --into also copies the library to <checkout>/bindings/ios/CVultiBlood/macos/
# (not in git) and the bindings to <checkout>/bindings/blood/ (in git).
#
# One package, not one library for each module: every Blood library holds the
# runtime, under the same blood_* names, and Blood takes only the @exports of
# the package it builds (it refuses a call to a dependency's). So the modules'
# files are put side by side in one package made here; each keeps its own
# namespace, and no source changes. They are taken from the commit VB_REV
# (default HEAD), so that work in progress in blood/ does not get in.
#
# Not built: x86_64. Blood 0.0.22 has no static library for it, and its
# shared one does not compile (reports/phase-5/slice.md). The app's
# Intel half is built without Blood.
set -eu
cd "$(dirname "$0")/.."
root=$(pwd)
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's
# Blood's own floor is 15.0; this is its documented way below it.
export MACOSX_DEPLOYMENT_TARGET=${MACOSX_DEPLOYMENT_TARGET:-14.0}
prefix=vulti_blood
rev=$(git rev-parse "${VB_REV:-HEAD}")
out=${VB_OUT:-$root/target/apple}

into=
if [ "${1:-}" = --into ]; then
    into=$(cd "$2" && pwd)
    shift 2
fi
[ $# -gt 0 ] || set -- behind list_model health login_page totp item genpass

want=$(cat BLOOD_VERSION) have=$(blood --version)
[ "$want" = "$have" ] || { echo "build-apple: installed '$have', pinned '$want' (BLOOD_VERSION)" >&2; exit 1; }

pkg=$out/src/app_mac
rm -rf "$out"
mkdir -p "$pkg"
caps=
for m in "$@"; do
    mkdir -p "$pkg/$m"
    for f in $(git ls-tree --name-only "$rev" "blood/$m/" | grep '\.blood$' | grep -v -e '_tests\.blood$' -e '/package\.blood$'); do
        git show "$rev:$f" > "$pkg/$m/$(basename "$f")"
    done
    # A module's capabilities are the package's.
    c=$(git show "$rev:blood/$m/package.blood" | sed -n 's/^ *caps: *\[\(.*\)\].*/\1/p')
    [ -z "$c" ] || caps="$caps${caps:+, }$c"
done
cat > "$pkg/package.blood" <<EOF
Package {
    name: "app_mac"
    version: "0.1.0"
    caps: [$caps]
    ffi: Ffi { symbols: ["vb_*"] }
}
EOF
echo "namespace app_mac" > "$pkg/app_mac.blood"

lib=$out/lib$prefix.a
(cd "$pkg" && blood check && blood build app_mac --release --emit staticlib --target macos-arm64 \
    --rt-prefix $prefix --emit-header "$out/$prefix.h" -o "$lib")

# Every function of the schemas is in the library, and no other.
for m in "$@"; do
    git show "$rev:seam/$m.h" > "$out/src/$m.h"
    bindgen/vbgen check "bindgen/schema/$m.toml" "$out/src/$m.h"
    bindgen/vbgen swift "bindgen/schema/$m.toml" -o "$out/bindings" --link static \
        --rt-prefix $prefix --condition VULTI_BLOOD > /dev/null
done
nm -gU "$lib" 2>/dev/null | awk 'NF == 3 && $3 ~ /^_vb_/ { print substr($3, 2) }' | sort > "$out/exports"
sed -n 's/^int32_t \(vb_[a-z0-9_]*\)(.*/\1/p' "$out"/bindings/CVb*/vb_*.h | sort > "$out/declared"
diff "$out/declared" "$out/exports"
minos=$(otool -l "$lib" | awk '$1 == "minos" { print $2 }' | sort -u)
[ "$minos" = "$MACOSX_DEPLOYMENT_TARGET" ] || { echo "build-apple: built for macOS $minos" >&2; exit 1; }

# And each schema says what its seam does, inside the frames too: that
# commit's golden vectors through the generated Swift.
mkdir -p "$out/vectors"
for m in "$@"; do
    v=$(git ls-tree --name-only "$rev" vectors/ | grep -E "^vectors/$m\.(tsv|jsonl|txt|bin)$") ||
        { echo "build-apple: $m has no vectors in $rev" >&2; exit 1; }
    git show "$rev:$v" > "$out/$v"
done
bindgen/check-vectors.sh "$lib" $prefix "$out/vectors" "$out/check" "$@"
echo "$rev" > "$out/revision"

if [ -n "$into" ]; then
    mkdir -p "$into/bindings/ios/CVultiBlood/macos"
    cp "$lib" "$into/bindings/ios/CVultiBlood/macos/"
    rm -rf "$into/bindings/blood"
    cp -R "$out/bindings" "$into/bindings/blood"
    cp "$out/revision" "$into/bindings/blood/REVISION"
fi
echo "$lib: $# modules of $rev, $(wc -l < "$out/exports" | tr -d ' ') functions, $(lipo -archs "$lib"), macOS $minos, $(stat -f %z "$lib") bytes"
