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
# The modules named, or every one that a harness of the root workspace loads by this script's name for it: `usage` (harness/) and each
# blood/<m> with a harness-<m> that is a member of the root Cargo.toml and has no build script of its own. Those that link the crypto seam (blob, device, share, vaults) need crypto-seam/build.sh first. The others link against
# their harness (harness-<m>/build-blood.sh) or are no library at all, and are not built from here.
if [ $# -eq 0 ]; then
    own=$(sed -n 's/^exclude = \[\(.*\)\]/\1/p' Cargo.toml | tr -d '",')
    set -- usage $(for d in harness-*/; do
        m=${d#harness-}; m=${m%/}
        case " $own " in *" harness-$m "*) continue ;; esac
        [ -f "blood/$m/package.blood" ] && ! ls "harness-$m"/build-*.sh >/dev/null 2>&1 && echo "$m"
    done)
fi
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
