#!/bin/sh
# Cargo for this crate alone: cargo.sh <folder> build --release ...
# The root workspace does not load while other harness crates are unfinished, so
# this makes a workspace of one in <folder>/ws, with the lock file it was tested with.
set -e
here=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$1/ws"; dir=$(cd "$1" && pwd); shift
ln -sfn "$here" "$dir/ws/harness-agent-net"
[ -e "$dir/ws/Cargo.lock" ] || cp "$here/notes/workspace.Cargo.lock" "$dir/ws/Cargo.lock"
cat > "$dir/ws/Cargo.toml" <<'T'
[workspace]
resolver = "2"
members = ["harness-agent-net"]
[profile.release]
lto = true
[profile.dev.package."*"]
opt-level = 3
T
cd "$dir/ws" && CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$dir/target}" MACOSX_DEPLOYMENT_TARGET=14.0 cargo "$@"
