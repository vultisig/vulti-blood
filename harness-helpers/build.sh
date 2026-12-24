#!/bin/bash
# Builds into the folder $1 all that the tests run: the Blood programs and
# libraries, Vulti's own helpers as they are in the commit APPS_COMMIT names
# (read out of the clone, which is not changed), the memory scanner, the
# Kotlin agent's jar; then the harness. Installs and registers nothing. After it:
#   export VB_HELPERS_BIN=$1 VB_HELPERS_KT=$1/kt VB_HELPERS_TMP=<a folder with a short path>
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$1"
out="$(cd "$1" && pwd)"
clone="${VULTI_CLONE:-/Users/dev/Dev/Vulti/vulti}"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 MACOSX_DEPLOYMENT_TARGET=14.0
export VB_HELPERS_LIBS="$out" CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$here/../target/m-helpers}"

cd "$here/../blood/helpers"
blood check
for p in mcp native_host; do blood build $p.main --release -o "$out/blood-$p"; done
blood build ssh_agent --release --emit staticlib -o "$out/libvb_ssh.a"
blood build agent --release --emit staticlib -o "$out/libvb_agent.a"

src="$out/vulti-src"
rm -rf "$src"
mkdir -p "$src"
git -C "$clone" archive "$(cat "$here/APPS_COMMIT")" Cargo.toml Cargo.lock crates apple/MCP apple/NativeHost | tar -x -C "$src"
# DEBUG: the helpers then take the socket's path from the environment.
swiftc -O -D DEBUG -swift-version 5 -o "$out/swift-mcp" "$src/apple/MCP/main.swift"
swiftc -O -D DEBUG -swift-version 5 -o "$out/swift-host" "$src/apple/NativeHost/main.swift"
(cd "$src" && CARGO_TARGET_DIR="$out/vulti-target" cargo build --release --locked --offline -j 6 -p vulti-host)
cp "$out/vulti-target/release/vulti-host" "$out/"
xcrun clang -dynamiclib -O1 -Wall -I "$here/../harness-kit/wipe" -o "$out/scan.dylib" "$here/wipe/scan.c"
"$here/kotlin/build.sh" "$out/kt"

cd "$here/.."
cargo build --release --offline -j 6 -p vb-helpers
