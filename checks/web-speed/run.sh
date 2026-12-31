#!/bin/sh
# run.sh NEW_FOLDER      what most of an unlock in the web app is, one P-384 key exchange, in wasm: the p384 crate that Vulti's Rust core calls (0.14.0, as its
# Cargo.lock has it) beside blood/p384, as the web app is built (--opt z) and for speed (--opt 3). Needs the pinned compiler's env.sh, cargo with the target
# wasm32-unknown-unknown, node. The whole app with 1,000 logins: node web-demo/speed.cjs.
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir "$1"; o=$(cd "$1" && pwd)
CARGO_TARGET_DIR=$o/t cargo build --locked --release --target wasm32-unknown-unknown --manifest-path "$here/rust/Cargo.toml"; cp "$o/t/wasm32-unknown-unknown/release/wr.wasm" "$o/rust.wasm"
cp -R "$here/../../blood/p384" "$o/"; rm -f "$o"/p384/*_tests.blood; echo 'Workspace { members: ["p384"] }' > "$o/workspace.blood"
for z in z 3; do (cd "$o" && blood build p384 --target wasm32-unknown-unknown --emit cdylib --release --opt $z -o "$o/b$z.wasm"); done
node "$here/time.mjs" "$o"
