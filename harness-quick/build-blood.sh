#!/bin/sh
# Builds blood/quick (release) as the static library this crate links, and as
# a cdylib for its size. Blood must be installed already (../BLOOD_VERSION).
# VQ_SRC names another copy of the package (the broken copies of the
# harness's self-test), VQ_OUT where its library goes.
set -eu
cd "$(dirname "$0")/.."
PATH="$HOME/.blood/bin:$PATH"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
# The build hash differs per platform; version and store vintage must match.
want=$(sed 's/(#[0-9a-f]*, /(/' BLOOD_VERSION)
have=$(blood --version | sed 's/(#[0-9a-f]*, /(/')
[ "$want" = "$have" ] || { echo "installed '$have', pinned '$want'" >&2; exit 1; }
out=${VQ_OUT:-$(pwd)/target/m-quick/blood}
src=${VQ_SRC:-$(pwd)/blood/quick}
# The package stands on copies: refuse stale ones.
[ -n "${VQ_SRC:-}" ] || harness-quick/sync-copies.sh --check
# No secret text copied by `.clone()` (blood/merge/entry.blood, "copying").
[ -n "${VQ_SRC:-}" ] || python3 -I scripts/check-clones.py merge quick
mkdir -p "$out"
cd "$src"
blood build quick --release --emit staticlib --emit-header "$out/vq.h" -o "$out/libvq_quick.a"
if [ "${VQ_DYLIB:-1}" = 1 ]; then
    mkdir -p "$out/dylib"
    # In a folder of its own: beside the .a the linker would take it instead.
    # The harness's two functions are looked up when it is loaded.
    blood build quick --release --emit cdylib -o "$out/dylib/libvq_quick.dylib" || echo "no cdylib (the library needs the harness's functions)" >&2
fi
ls -l "$out"
