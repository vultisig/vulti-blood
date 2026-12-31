#!/bin/sh
# Builds blood/shares (release) as the static library this crate links.
# The compiler is release/pins' (scripts/compiler.sh).
#
#   target/m-shares/blood/libvsh_shares.a
#
# VSH_PKG=<dir> builds another copy of the package (the deliberately broken
# ones of the report) into VSH_OUT=<dir>.
set -eu
cd "$(dirname "$0")/.."
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
scripts/compiler.sh harness-shares   # release/pins' compiler and no other (VB_BLOOD=<version>: a trial)
if [ -z "${VSH_PKG:-}" ]; then harness-shares/sync-copies.sh --check; fi
out=${VSH_OUT:-$(pwd)/target/m-shares/blood}
mkdir -p "$out"
cd "${VSH_PKG:-blood/shares}"
blood build shares --release --emit staticlib --emit-header "$out/vsh.h" -o "$out/libvsh_shares.a"
ls -l "$out"
