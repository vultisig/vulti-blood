#!/bin/sh
# Builds the compiler fork vulti/all-0.0.23 and checks it. macOS arm64 or Linux. See ../build-macos.md
#   build.sh <blood 0.0.23, upstream's> <checkout of vultisig/blood at the branch> <output folder, outside the checkout>
# Afterwards:  . <output folder>/env.sh
set -eu
seed=$1 src=$(cd "$2" && pwd); mkdir -p "$3"; out=$(cd "$3" && pwd); here=$(cd "$(dirname "$0")" && pwd)
want=0236ff9a93e51378d030e6e6fc9da5fd278be712
unset BLOOD_STD_STORE BLOOD_DB BLOOD_LTO BLOOD_CC BLOOD_CPU 2>/dev/null || true
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
case "$("$seed" --version)" in "blood 0.0.23 "*) ;; *) echo "the seed must be blood 0.0.23, this is: $("$seed" --version)" >&2; exit 1 ;; esac
[ "$(git -C "$src" rev-parse HEAD)" = $want ] || { echo "the checkout is not at $want" >&2; exit 1; }
[ -z "$(git -C "$src" status --porcelain)" ] || { echo "the checkout has changes" >&2; exit 1; }
mkdir -p "$out/cache-seed" "$out/cache"
echo "1. the compiler"; (cd "$src" && BLOOD_CACHE_DIR="$out/cache-seed" "$seed" build --dev blood.drive.main -o "$out/blood")
echo "2. its standard library"; [ ! -d "$out/std-store" ] || { chmod -R u+rwX "$out/std-store"; rm -rf "${out:?}/std-store"; }
(cd "$src" && BLOOD_CACHE_DIR="$out/cache" "$out/blood" build --std-store "$out/std-store")
cat > "$out/env.sh" <<EOF
# The fork as \`blood\`, on clang alone, with a cache of its own.
export PATH="$out/bin:\$PATH" BLOOD_STD_STORE="$out/std-store" BLOOD_CACHE_DIR="$out/cache"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_RELEASE_CC=clang
unset BLOOD_DB BLOOD_LTO BLOOD_CC BLOOD_CPU
EOF
mkdir -p "$out/bin"; ln -sf "$out/blood" "$out/bin/blood"
. "$out/env.sh"; blood --version
echo "3. what only the fork accepts"
for mark in constant_time scrub; do w=$out/check-$mark; rm -rf "${w:?}"; mkdir "$w"
    printf 'Package { name: "mark", version: "0.1.0", ffi: Ffi { symbols: ["mk_*"] } }\n' > "$w/package.blood"
    printf 'namespace mark\n@%s\n@export("mk_x") pub fn mk_x(k: u64) -> u64 { k ^ 3 }\n' $mark > "$w/lib.blood"
    (cd "$w" && blood build . --release --emit staticlib -o lib.a > log 2>&1) || { echo "@$mark: FAILED"; cat "$w/log"; exit 1; }
    echo "@$mark: builds"
done
echo "4. (some minutes, 6 GB) the fork's own end-to-end tests: a trap wipes a Secret; a marked function leaves nothing"
(cd "$src" && unset BLOOD_STD_STORE && export BLOOD_TEST_TIMEOUT_MS=300000 && blood test compiler/drive/trap_wipe_e2e_tests.blood compiler/drive/scrub_e2e_tests.blood std/rt/trap_wipe_tests.blood std/crypto/ct_tests.blood std/rt/slab_tests.blood)
{ shasum -a 256 "$out/blood" 2>/dev/null || sha256sum "$out/blood"; } | cut -c1-64
