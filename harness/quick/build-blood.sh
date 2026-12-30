#!/bin/sh
# Builds blood/quick (release) as the static library this crate links, and as
# a cdylib for its size. Blood must be installed already (../../BLOOD_VERSION).
# VQ_SRC names another copy of the package (the broken copies of the
# harness's self-test), VQ_OUT where its library goes.
set -eu
cd "$(dirname "$0")/../.."
# The caller's Blood first (the fork's env.sh puts it there), then the
# installed one. Which one it is, is printed: the fork calls itself 0.0.23 as
# upstream's does, and only the hash tells them apart.
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
echo "build-blood: $(command -v blood), $(blood --version)"
# The build hash differs per platform; version and store vintage must match,
# or VB_BLOOD=<version> says that another is meant.
want=$(sed 's/(#[0-9a-f]*, /(/' BLOOD_VERSION)
have=$(blood --version | sed 's/(#[0-9a-f]*, /(/')
[ "$want" = "$have" ] || case "$have" in
    "blood ${VB_BLOOD:-none} "*) ;;
    *) echo "this is '$have', pinned is '$want': VB_BLOOD=<version> to build with it" >&2; exit 1 ;;
esac
out=${VQ_OUT:-$(pwd)/target/m-quick/blood}
src=${VQ_SRC:-$(pwd)/blood/quick}
# The package stands on copies: refuse stale ones.
[ -n "${VQ_SRC:-}" ] || harness/quick/sync-copies.sh --check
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
