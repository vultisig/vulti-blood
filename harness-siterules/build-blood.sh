#!/bin/sh
# Builds blood/sites (release) as the static library this crate links. VS_SRC
# names another copy of the package, VS_OUT where its library goes.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
"$root/scripts/compiler.sh" harness-siterules   # release/pins' compiler and no other (VB_BLOOD=<version>: a trial)
"$root/blood/sites/sync.sh" --check
out=${VS_OUT:-$root/target/m-siterules/blood}
mkdir -p "$out"
cd "${VS_SRC:-$root/blood/sites}"
blood build sites --release --emit staticlib -o "$out/libvs_sites.a"
ls -l "$out/libvs_sites.a"
