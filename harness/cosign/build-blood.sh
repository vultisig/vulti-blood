#!/bin/sh
# Builds blood/cosign (release) as the static library this crate links.
# Blood must be installed already (../../BLOOD_VERSION).
#
#   target/m-cosign/blood/libvco_cosign.a
#
# VCO_PKG=<dir> builds another copy of the package (the deliberately broken
# ones of the report) into VCO_OUT=<dir>.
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
if [ -z "${VCO_PKG:-}" ]; then harness/cosign/sync-copies.sh --check; fi
out=${VCO_OUT:-$(pwd)/target/m-cosign/blood}
mkdir -p "$out"
cd "${VCO_PKG:-blood/cosign}"
blood build cosign --release --emit staticlib --emit-header "$out/vco.h" -o "$out/libvco_cosign.a"
ls -l "$out"
