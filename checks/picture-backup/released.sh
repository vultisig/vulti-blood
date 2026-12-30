#!/bin/sh
# The released cores, unchanged, on what run.py wrote.   released.sh <folder of run.py's files> <a new folder> [tag ...]
# Clones vultisig/vulti (public) and builds each tag with the crates of its own Cargo.lock. Some minutes.
set -eu
here=$(cd "$(dirname "$0")" && pwd); files=$(cd "$1" && pwd); mkdir -p "$2"; w=$(cd "$2" && pwd); shift 2
[ $# -gt 0 ] || set -- v26.6 v26.7 v26.8 v26.9
[ -d "$w/v.git" ] || git clone -q --bare https://github.com/vultisig/vulti "$w/v.git"
bad=0
for t in "$@"; do
    rm -rf "${w:?}/$t"; mkdir "$w/$t"; git --git-dir="$w/v.git" archive "$t" | tar x -C "$w/$t"
    mkdir -p "$w/$t/crates/vulti-ffi/examples"; cp "$here/released.rs" "$w/$t/crates/vulti-ffi/examples/"
    echo "$t $(git --git-dir="$w/v.git" rev-parse "$t^{commit}")"
    (cd "$w/$t" && CARGO_TARGET_DIR="$w/$t/target" CARGO_PROFILE_RELEASE_LTO=off cargo run -q --release --locked -p vulti-ffi --example released -- "$files") || bad=1
    rm -rf "$w/$t"
done
exit $bad
