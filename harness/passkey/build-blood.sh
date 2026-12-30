#!/bin/sh
# Builds blood/passkey (release) as the static library this crate links, and
# as a cdylib for its size. Blood must be installed already (../../BLOOD_VERSION).
# VPK_SRC names another copy of the package (the broken copies of the
# harness's self-test), VPK_OUT where its library goes.
set -eu
cd "$(dirname "$0")/../.."
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's
# The build hash differs per platform; version and store vintage must match.
want=$(sed 's/(#[0-9a-f]*, /(/' BLOOD_VERSION)
have=$(blood --version | sed 's/(#[0-9a-f]*, /(/')
[ "$want" = "$have" ] || case "$have" in
    "blood ${VB_BLOOD:-none} "*) ;;
    *) echo "this is '$have', pinned is '$want': VB_BLOOD=<version> to build with it" >&2; exit 1 ;;
esac
[ -n "${VPK_SRC:-}" ] || harness/passkey/sync-copies.sh --check
# No secret text copied by `.clone()` (blood/merge/entry.blood, "copying").
[ -n "${VPK_SRC:-}" ] || python3 -I scripts/check-clones.py merge passkey
out=${VPK_OUT:-$(pwd)/target/m-passkey/blood}
src=${VPK_SRC:-$(pwd)/blood/passkey}
mkdir -p "$out"
cd "$src"
blood build passkey --release --emit staticlib --emit-header "$out/vpk.h" -o "$out/libvpk_passkey.a"
mkdir -p "$out/dylib"
# In a folder of its own: beside the .a the linker would take it instead.
blood build passkey --release --emit cdylib -o "$out/dylib/libvpk_passkey.dylib"
ls -l "$out" "$out/dylib"
