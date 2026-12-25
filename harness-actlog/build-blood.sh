#!/bin/sh
# Builds blood/actlog (release) as the static library this crate links.
# Blood must be installed already (../BLOOD_VERSION).
#
#   target/m-actlog/blood/libva_actlog.a
#
# VA_PKG=<dir> builds another copy of the package (the deliberately broken
# ones of the report) into VA_OUT=<dir>.
set -eu
cd "$(dirname "$0")/.."
PATH="$HOME/.blood/bin:$PATH"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
# The build hash differs per platform; version and store vintage must match.
want=$(sed 's/(#[0-9a-f]*, /(/' BLOOD_VERSION)
have=$(blood --version | sed 's/(#[0-9a-f]*, /(/')
[ "$want" = "$have" ] || { echo "installed '$have', pinned '$want'" >&2; exit 1; }
if [ -z "${VA_PKG:-}" ]; then harness-actlog/sync-copies.sh --check; fi
out=${VA_OUT:-$(pwd)/target/m-actlog/blood}
mkdir -p "$out"
cd "${VA_PKG:-blood/actlog}"
blood build actlog --release --emit staticlib --emit-header "$out/va.h" -o "$out/libva_actlog.a"
ls -l "$out"
