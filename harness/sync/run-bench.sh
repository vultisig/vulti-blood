#!/bin/sh
# The benchmark, on a library of its own (build-blood.sh bench).
#   harness/sync/run-bench.sh [part of a row's name]...
set -eu
cd "$(dirname "$0")"
./build-blood.sh bench >/dev/null
export CARGO_TARGET_DIR=$PWD/../../target/m-sync-bench VY_BLOOD_LIB_DIR=$PWD/../../target/m-sync/blood-bench
cargo build --offline --release --features bench --bin bench --quiet
sha256sum "$VY_BLOOD_LIB_DIR/libvy_sync.a" | sed "s#  .*#  libvy_sync.a, staticlib, ${BLOOD_RELEASE_CC:-the built-in back end}, with the benchmark in it#"
uptime
exec "$CARGO_TARGET_DIR/release/bench" "$@"
