#!/bin/sh
# The benchmark, on a library of its own (build-blood.sh bench).
#   harness-sync/run-bench.sh [part of a row's name]...
set -eu
cd "$(dirname "$0")"
./build-blood.sh bench >/dev/null
export CARGO_TARGET_DIR=$PWD/../target/m-sync-bench VY_BLOOD_LIB_DIR=$PWD/../target/m-sync/blood-bench
cargo build --offline --release --features bench --bin bench 2>&1 | grep -E '^(warning: unused|error)|^ +-->' >&2 || true
uptime
exec "$CARGO_TARGET_DIR/release/bench" "$@"
