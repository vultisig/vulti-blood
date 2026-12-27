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
# The modules named, or every package under blood/.
if [ $# -eq 0 ]; then
    set -- $(for d in blood/*/package.blood; do basename "$(dirname "$d")"; done)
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
