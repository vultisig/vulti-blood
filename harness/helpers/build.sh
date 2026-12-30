#!/bin/bash
# Builds into the folder $1 what the tests run. The parts, all of them when none
# is named:
#   relays  the Blood relays; Vulti's own as they are in the commit APPS_COMMIT
#           names (read out of the clone, which is not changed): the Swift
#           vulti-mcp and vulti-native-host, the Rust vulti-relay, vulti-host
#   test    with relays: Blood's own tests and lint first
#   agents  the Blood SSH agent and agent, the Kotlin agent of AGENT_COMMIT
# and always the memory scanner and the harness. Installs and registers nothing.
# Off macOS the Swift originals are left out (no swiftc, no Foundation of
# Apple's): what compares with them says that they are not built, and fails.
# JAVA_HOME names a JDK 17 there, and kotlinc is on the PATH.
# After it:
#   export VB_HELPERS_BIN=$1 VB_HELPERS_KT=$1/kt VB_HELPERS_TMP=<a folder with a short path>
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$1"
out="$(cd "$1" && pwd)"
shift
parts=" ${*:-relays agents} "
clone="${VULTI_CLONE:-${VULTI_REPO:-$(git -C "$(dirname "$0")" rev-parse --show-toplevel)/../vulti}}"
jobs="${JOBS:-4}"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 MACOSX_DEPLOYMENT_TARGET=14.0
export VB_HELPERS_LIBS="$out" CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$here/../../target/m-helpers}"

if [[ $parts == *" relays "* ]]; then
  # In a workspace of their own, so that they build whatever state the other
  # packages of blood/helpers are in.
  blood="$out/blood-src"
  mkdir -p "$blood"
  if command -v rsync > /dev/null; then
    rsync -a --delete "$here"/../../blood/helpers/{relay,mcp,native_host} "$blood/"
  else
    # Into an empty folder, so that nothing old is built.
    [ -z "$(ls "$blood")" ] || { echo "build: no rsync, and $blood is not empty: name another folder" >&2; exit 1; }
    cp -R "$here"/../../blood/helpers/{relay,mcp,native_host} "$blood/"
  fi
  echo 'Workspace { members: ["relay", "mcp", "native_host"] }' > "$blood/workspace.blood"
  cd "$blood"
  blood check
  if [[ $parts == *" test "* ]]; then blood test --release; blood lint; fi
  for p in mcp native_host; do blood build $p.main --release -o "$out/blood-$p"; done
  blood build mcp.probe --release -o "$out/blood-probe"

  src="$out/vulti-src"
  rm -rf "$src"
  mkdir -p "$src"
  shared="apple/Helpers/Relay.swift apple/Shared/Core/RawJSON.swift"
  # shellcheck disable=SC2086
  git -C "$clone" archive "$(cat "$here/APPS_COMMIT")" Cargo.toml Cargo.lock crates apple/MCP apple/NativeHost $shared | tar -x -C "$src"
  if [ "$(uname -s)" = Darwin ]; then
  # DEBUG: the helpers then take the socket's path from the environment. The
  # files are those of the targets VultiMCP and VultiNativeHost (apple/project.yml).
  for p in mcp:MCP host:NativeHost; do
    # shellcheck disable=SC2086
    (cd "$src" && swiftc -O -D DEBUG -swift-version 5 -o "$out/swift-${p%%:*}" "apple/${p##*:}/main.swift" $shared)
  done
  # What the relays read out of a message, one at a time: RawJSON.swift, and PassingId out of the helper.
  cp "$here/swift/rawjson.swift" "$src/main.swift"
  sed -n '/^final class PassingId {/,/^}/p' "$src/apple/MCP/main.swift" | cat <(echo "import Foundation") - > "$src/passing.swift"
  # shellcheck disable=SC2086
  (cd "$src" && swiftc -O -swift-version 5 -o "$out/swift-rawjson" main.swift passing.swift $shared)
  # Vulti's own test of its helpers, to run on the Blood ones: `helpers-test MCP HOST FOLDER`.
  git -C "$clone" archive "$(cat "$here/APPS_COMMIT")" apple/Harness/HelpersTest.swift apple/Shared/Core/BrowserBridge.swift | tar -x -C "$src"
  sed -n '/^enum NativeFrame {/,/^}/p' "$src/apple/Shared/Core/BrowserBridge.swift" | cat <(echo "import Foundation") - > "$src/frame.swift"
  mkdir -p "$src/own"
  cp "$here"/swift/own/*.swift "$src/own/"
  (cd "$src" && swiftc -O -swift-version 5 -o "$out/helpers-test" own/main.swift own/support.swift frame.swift apple/Harness/HelpersTest.swift apple/Shared/Core/RawJSON.swift)
  fi
  # Optimised, with debug assertions: the Rust relay then takes the path too.
  (cd "$src" && CARGO_TARGET_DIR="$out/vulti-target" CARGO_PROFILE_RELEASE_DEBUG_ASSERTIONS=true \
    cargo build --release --locked --offline -j "$jobs" -p vulti-host -p vulti-relay)
  cp "$out/vulti-target/release/vulti-host" "$out/vulti-target/release/vulti-relay" "$out/"
fi

if [[ $parts == *" agents "* ]]; then
  cd "$here/../../blood/helpers"
  blood build ssh_agent --release --emit staticlib -o "$out/libvb_ssh.a"
  blood build agent --release --emit staticlib -o "$out/libvb_agent.a"
  "$here/kotlin/build.sh" "$out/kt"
fi

if [ "$(uname -s)" = Darwin ]; then
  xcrun clang -dynamiclib -O1 -Wall -I "$here/../kit/wipe" -o "$out/scan.dylib" "$here/wipe/scan.c"
else
  cc -shared -fPIC -D_GNU_SOURCE -O1 -Wall -I "$here/../kit/wipe" -o "$out/scan.so" "$here/wipe/scan.c" -lpthread
fi
cd "$here/../.."
cargo build --release --offline -j "$jobs" -p vb-helpers
