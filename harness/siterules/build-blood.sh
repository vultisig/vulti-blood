#!/bin/sh
# Builds blood/sites (release) as the static library this crate links. VS_SRC
# names another copy of the package, VS_OUT where its library goes.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's
want=$(sed 's/(#[0-9a-f]*, /(/' "$root/BLOOD_VERSION")
have=$(blood --version | sed 's/(#[0-9a-f]*, /(/')
[ "$want" = "$have" ] || case "$have" in
    "blood ${VB_BLOOD:-none} "*) ;;
    *) echo "this is '$have', pinned is '$want': VB_BLOOD=<version> to build with it" >&2; exit 1 ;;
esac
"$root/blood/sites/sync.sh" --check
out=${VS_OUT:-$root/target/m-siterules/blood}
mkdir -p "$out"
cd "${VS_SRC:-$root/blood/sites}"
blood build sites --release --emit staticlib -o "$out/libvs_sites.a"
ls -l "$out/libvs_sites.a"
