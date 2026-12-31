#!/bin/sh
# Builds the Blood modules as the C libraries the harness loads:
#   target/blood/libvb_usage.dylib   the usage seam (seam/usage.h); .so off macOS
#   target/blood/vb_usage.h          the header Blood writes for it
# Release build. Blood must be installed already (BLOOD_VERSION says which).
set -eu
cd "$(dirname "$0")/.."
PATH="$PATH:$HOME/.blood/bin"
export PATH
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's

# The build hash differs per platform; version and store vintage must match.
want=$(sed 's/(#[0-9a-f]*, /(/' BLOOD_VERSION 2>/dev/null || true)
have=$(blood --version | sed 's/(#[0-9a-f]*, /(/')
case "$have" in "blood ${VB_BLOOD:-none} "*) want= ;; esac   # VB_BLOOD=<version>: that one is meant
if [ -n "$want" ] && [ "$want" != "$have" ]; then
    echo "build-blood: installed '$have', pinned '$want' (BLOOD_VERSION)" >&2
    exit 1
fi

out=$(pwd)/target/blood
mkdir -p "$out"
root=$(pwd)
# The modules named. With none: those the root workspace's tests load, so that a clean checkout needs this one command before `cargo test`.
# Not "every package under blood/": most of those are no library of their own. The 25 harnesses outside the root workspace (Cargo.toml,
# exclude) build theirs with their own build-blood.sh, and five of those modules cannot be linked alone at all: actlog, quick, sites, sync
# and vault call a function of their harness (va_, vq_, vs_, vy_, vv_host_psl_domain, defined in harness-actlog, -quick, -siterules, -sync,
# -vault), so here they end "undefined symbol". harness-sites is the Rust for sites; blood/sites is harness-siterules'.
list=; [ "${1:-}" != --list ] || { list=1; shift; }
if [ $# -eq 0 ]; then
    set -- behind blob code_import csv device genpass health idscan item list_model login_page merge password_import \
        picture picture_gallery picture_key psl share sjson totp usage vaults
fi
[ -z "$list" ] || { echo "$@"; exit 0; }   # --list: the names alone (scripts/changed.py)
# blob, device, share and vaults link the Rust side of the reverse seam (their package.blood: crypto/libvulti_crypto). It is built first,
# every time: cargo knows whether it is fresh (seconds when it is), a file's being there does not.
for m in "$@"; do
    [ ! -f "blood/$m/crypto/libvulti_crypto.tbd" ] || { crypto-seam/build.sh >&2; break; }
done
# The name vb_kit::Lib looks for.
ext=so
[ "$(uname -s)" != Darwin ] || ext=dylib
for m in "$@"; do
    # No secret text copied by `.clone()` (blood/merge/entry.blood, "copying").
    case $m in merge|device) python3 -I "$root/scripts/check-clones.py" merge "$m" ;; esac
    cd "$root/blood/$m"
    blood build "$m" --release --emit cdylib --emit-header "$out/vb_$m.h" -o "$out/libvb_$m.$ext"
    ls -l "$out/libvb_$m.$ext"
done
