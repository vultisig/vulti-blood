#!/bin/sh
# Builds blood/seal (release) as the static library this crate links.
# Blood must be installed already (../../BLOOD_VERSION).
#
#   target/m-seal/blood/libvs_seal.a
#
# VS_PKG=<dir> builds another copy of the package (the deliberately broken
# ones of the report) into VS_OUT=<dir>.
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
if [ -z "${VS_PKG:-}" ]; then harness/seal/sync-copies.sh --check; fi
out=${VS_OUT:-$(pwd)/target/m-seal/blood}
mkdir -p "$out"
cd "${VS_PKG:-blood/seal}"
blood build seal --release --emit staticlib --emit-header "$out/vs.h" -o "$out/libvs_seal.a"
ls -l "$out"
