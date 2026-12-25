#!/bin/sh
# Builds blood/sshroot (release) as the static library this crate links.
# Blood must be installed already (../BLOOD_VERSION).
#
#   target/m-sshroot/blood/libvr_sshroot.a
#
# VR_PKG=<dir> builds another copy of the package (the deliberately broken
# ones of the report) into VR_OUT=<dir>.
set -eu
cd "$(dirname "$0")/.."
PATH="$HOME/.blood/bin:$PATH"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
# The build hash differs per platform; version and store vintage must match.
want=$(sed 's/(#[0-9a-f]*, /(/' BLOOD_VERSION)
have=$(blood --version | sed 's/(#[0-9a-f]*, /(/')
[ "$want" = "$have" ] || { echo "installed '$have', pinned '$want'" >&2; exit 1; }
if [ -z "${VR_PKG:-}" ]; then harness-sshroot/sync-copies.sh --check; fi
out=${VR_OUT:-$(pwd)/target/m-sshroot/blood}
mkdir -p "$out"
cd "${VR_PKG:-blood/sshroot}"
blood build sshroot --release --emit staticlib --emit-header "$out/vr.h" -o "$out/libvr_sshroot.a"
ls -l "$out"
