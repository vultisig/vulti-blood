#!/bin/bash
# build.sh VULTI_CHECKOUT OUT   (macOS) builds what the checks of mcp-hang.md run, and runs the quick ones:
#   the Swift helpers with DEBUG (test sockets), Vulti's own HelpersTest, the id finder's fuzz, vulti-relay
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; W="$(cd "$1" && pwd)"; mkdir -p "$2"; O="$(cd "$2" && pwd)"
own="$here/../../../harness/helpers/swift/own"; A="$W/apple"
export MACOSX_DEPLOYMENT_TARGET=14.0
shared=("$A/Helpers/Relay.swift" "$A/Shared/Core/RawJSON.swift")
swiftc -O -D DEBUG -swift-version 5 -o "$O/mcp" "$A/MCP/main.swift" "${shared[@]}"
swiftc -O -D DEBUG -swift-version 5 -o "$O/host" "$A/NativeHost/main.swift" "${shared[@]}"
(echo "import Foundation"; sed -n '/^enum NativeFrame {/,/^}/p' "$A/Shared/Core/BrowserBridge.swift") > "$O/frame.swift"
swiftc -O -swift-version 5 -o "$O/helpers-test" "$own/main.swift" "$own/support.swift" "$O/frame.swift" "$A/Harness/HelpersTest.swift" "$A/Shared/Core/RawJSON.swift"
mkdir -p "$O/fuzz"; cp "$here/fuzz.swift" "$O/fuzz/main.swift"
(echo "import Foundation"; sed -n '/^final class PassingId {/,/^}/p' "$A/MCP/main.swift") > "$O/fuzz/passing.swift"
swiftc -O -swift-version 5 -o "$O/fuzz/run" "$O/fuzz/main.swift" "$O/fuzz/passing.swift" "${shared[@]}"
CARGO_TARGET_DIR="$O/cargo" CARGO_PROFILE_RELEASE_DEBUG_ASSERTIONS=true cargo build --release --offline --locked -j 6 -p vulti-relay --manifest-path "$W/Cargo.toml"
cp "$O/cargo/release/vulti-relay" "$O/"
rm -rf "$O/run"; "$O/helpers-test" "$O/mcp" "$O/host" "$O/run"
"$O/fuzz/run" "$O/lines"
