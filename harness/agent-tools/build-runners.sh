#!/bin/bash
# build-runners.sh OUT COMMIT base|rule|wrap|off
# Builds, from Vulti's sources at COMMIT read out of the clone with `git
# archive`, unmodified, and only under OUT, the two tool layers of the apps over
# the vaults in memory here:
#   kotlin.jar  engine and desktop: AgentRotations*.kt and AgentMcpLocal.kt
#   swift       AgentRotation*.swift and AgentMCP.swift
# base: before the rule on new sites. rule: from the commit that has it.
# wrap: the wrappers of the core, the switch on. Else the apps' own code: off.
# off: the same wrappers, the switch off: the old Kotlin as a release build runs it
# (Kotlin only; for a commit that has the wrappers and the files named Before).
# On Linux: the Kotlin side only (give "kotlin" to threeway and attacks).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="$1"; commit="$2"; when="$3"
clone="${VULTI_CLONE:-${VULTI_REPO:-$(git -C "$(dirname "$0")" rev-parse --show-toplevel)/../vulti}}"
src="$out/src"
rm -rf "$src" "$out/gen"
mkdir -p "$src" "$out/gen"
git -C "$clone" archive "$commit" | tar -x -C "$src"
[ -n "${VB_SKIP_CORE:-}" ] || (cd "$src" && . scripts/env.sh && CARGO_TARGET_DIR="${VB_TARGET:-$out/target}" cargo build --offline --release -j 6 -p vulti-ffi)
[ "$(uname -s)" = Linux ] && lib=so || lib=dylib
cp "${VB_TARGET:-$out/target}"/release/libvulti_ffi.{$lib,a} "$out/"
kt="$src/android/vault/src"; dk="$src/desktop/src/main/kotlin/com/vulti/desktop/core"; sw="$src/apple/Shared/Core"

cut_out() {
  awk -v start="$2" -v file="$1" '
    !on && index($0, start) == 1 {
      found++; print
      match($0, /^ */); indent = RLENGTH
      if ($0 ~ /\{$/ || $0 ~ /[,(]$/) { on = 1 } else print ""
      next
    }
    on { print; match($0, /^ */); if (RLENGTH == indent && $0 ~ /^ *\}/) { on = 0; print "" } }
    END { if (found != 1) { print "build-runners: " found+0 " of \"" start "\" in " file > "/dev/stderr"; exit 1 } }' "$1"
}
{
  echo "import Foundation"; echo "import Security"
  for t in "enum Sites {" "enum RustCore {" "enum SitesBefore {" "private final class RootCache" "private final class LabelCache"; do cut_out "$sw/QuickTier.swift" "$t"; done
  echo "extension Entry { var isLive: Bool { !deleted && retiredAt == 0 } }"
  echo "enum EntryList {"
  for f in rootKey new loginPage shownPage agentPage; do cut_out "$sw/EntryList.swift" "    static func $f("; done
  echo "}"
  echo "enum Items {"; echo "    static let kinds: [ItemKind] = itemKinds()"
  cut_out "$sw/Items.swift" "    static func kind("; cut_out "$sw/Items.swift" "    static func new("; cut_out "$sw/Items.swift" "    private static func cleaned("
  echo "}"
  echo "typealias JSON = [String: Any]"
  echo "enum Wire {"
  for f in parse json hex random; do cut_out "$sw/Wire.swift" "    static func $f("; done
  echo "}"
  cut_out "$sw/Identity.swift" "enum SecretRead {"; cut_out "$sw/Identity.swift" "protocol SecretStore"; cut_out "$sw/Identity.swift" "extension SecretStore"
  echo "enum PasswordImportBefore {"; cut_out "$sw/PasswordImport.swift" "    static func newEntry("; echo "}"
} > "$out/gen/Cut.swift"
[ $when != base ] && swrot=("$sw"/AgentRotation*.swift "$sw"/AgentMCP*.swift) || swrot=("$sw"/AgentRotation.swift "$sw"/AgentMCP.swift)
jna="${VB_JNA:-$clone/bindings/kotlin-smoke/lib/jna-5.17.0.jar}"
sw_dir=off; on=(); [ $when = wrap ] && { sw_dir=on; on=(-D VULTI_RUST); }
export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk@17}"
( kotlinc -nowarn -jvm-target 17 -cp "$jna" -d "$out/engine.jar" "$src/bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt" "$kt"/main/java/com/vulti/engine/*.kt "$kt"/rust/$sw_dir/*.kt
  kotlinc -nowarn -jvm-target 17 -include-runtime -cp "$out/engine.jar:$jna" -d "$out/agent.jar" "$dk"/AgentRotations*.kt "$dk"/AgentMcp*.kt "$here"/kotlin/*.kt "$here/kotlin/${when/off/wrap}"/*.kt ) &
a=$!
if [ $lib = so ] || [ $when = off ]; then wait $a; exit; fi
swiftc "${on[@]+"${on[@]}"}" -O -wmo -swift-version 5 -suppress-warnings -target arm64-apple-macosx14.0 -module-name Runner -o "$out/swift" \
  -I "$src/bindings/swift" -Xcc -fmodule-map-file="$src/bindings/swift/vulti_ffiFFI.modulemap" \
  "${swrot[@]}" "$sw/RawJSON.swift" "$out/gen/Cut.swift" "$here"/swift/*.swift "$here/swift/$when"/*.swift "$src/bindings/swift/vulti_ffi.swift" \
  "$out/libvulti_ffi.a" -framework Security -framework CoreFoundation -framework SystemConfiguration
wait $a
