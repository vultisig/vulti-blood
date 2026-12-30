#!/bin/sh
# Builds blood/unlock (release) as the static library this crate links.
# Blood must be installed already (../../BLOOD_VERSION).
#
#   target/m-unlock/blood/libvun_unlock.a
#
# VUN_PKG=<dir> builds another copy of the package (the deliberately broken
# ones of the report) into VUN_OUT=<dir>.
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
if [ -z "${VUN_PKG:-}" ]; then harness/unlock/sync-copies.sh --check; fi
out=${VUN_OUT:-$(pwd)/target/m-unlock/blood}
mkdir -p "$out"
cd "${VUN_PKG:-blood/unlock}"
blood build unlock --release --emit staticlib --emit-header "$out/vun.h" -o "$out/libvun_unlock.a"
ls -l "$out"
# The optimiser once left the stack overwriting out (reports/crypto/unlock.md).
if command -v objdump >/dev/null && [ "$(uname)" = Linux ] && [ -z "${VUN_PKG:-}" ]; then
    python3 -I "$OLDPWD/harness/unlock/tools/overwrite.py" "$out/libvun_unlock.a"
fi
