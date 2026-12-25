#!/bin/sh
# Builds blood/sites (release) as the static library this crate links. VS_SRC
# names another copy of the package, VS_OUT where its library goes.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
PATH="$HOME/.blood/bin:$PATH"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
want=$(sed 's/(#[0-9a-f]*, /(/' "$root/BLOOD_VERSION")
have=$(blood --version | sed 's/(#[0-9a-f]*, /(/')
[ "$want" = "$have" ] || { echo "installed '$have', pinned '$want'" >&2; exit 1; }
"$root/blood/sites/sync.sh" --check
out=${VS_OUT:-$root/target/m-siterules/blood}
mkdir -p "$out"
cd "${VS_SRC:-$root/blood/sites}"
blood build sites --release --emit staticlib -o "$out/libvs_sites.a"
ls -l "$out/libvs_sites.a"
