#!/bin/sh
# Builds blood/vault3 (release) as the static library this crate links.
# The compiler is release/pins' (scripts/compiler.sh).
#
#   target/m-vault3/blood/libvk3_vault3.a
#
# VK3_PKG=<dir> builds another copy of the package (the deliberately broken
# ones of the report) into VK3_OUT=<dir>.
set -eu
cd "$(dirname "$0")/.."
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
scripts/compiler.sh harness-vault3   # release/pins' compiler and no other (VB_BLOOD=<version>: a trial)
if [ -z "${VK3_PKG:-}" ]; then harness-vault3/sync-copies.sh --check; fi
out=${VK3_OUT:-$(pwd)/target/m-vault3/blood}
mkdir -p "$out"
cd "${VK3_PKG:-blood/vault3}"
blood build vault3 --release --emit staticlib --emit-header "$out/vk3.h" -o "$out/libvk3_vault3.a"
ls -l "$out"
