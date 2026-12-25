#!/bin/sh
# Builds blood/emergency (release) as the static library this crate links.
# Blood must be installed already (../BLOOD_VERSION).
#
#   target/m-emergency/blood/libvem_emergency.a
#
# VE_PKG=<dir> builds another copy of the package (the deliberately broken
# ones of the report) into VE_OUT=<dir>.
set -eu
cd "$(dirname "$0")/.."
PATH="$HOME/.blood/bin:$PATH"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
# The build hash differs per platform; version and store vintage must match.
want=$(sed 's/(#[0-9a-f]*, /(/' BLOOD_VERSION)
have=$(blood --version | sed 's/(#[0-9a-f]*, /(/')
[ "$want" = "$have" ] || { echo "installed '$have', pinned '$want'" >&2; exit 1; }
if [ -z "${VE_PKG:-}" ]; then harness-emergency/sync-copies.sh --check; fi
out=${VE_OUT:-$(pwd)/target/m-emergency/blood}
mkdir -p "$out"
cd "${VE_PKG:-blood/emergency}"
blood build emergency --release --emit staticlib --emit-header "$out/vem.h" -o "$out/libvem_emergency.a"
ls -l "$out"
