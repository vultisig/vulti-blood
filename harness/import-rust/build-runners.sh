#!/bin/bash
# build-runners.sh OUT COMMIT
# Builds, from Vulti's sources at COMMIT read out of the clone with `git
# archive`, unmodified, and only under OUT:
#   libvulti_ffi.dylib   the core
#   kotlin.jar           the whole Kotlin engine with the project's bindings
#   swift-on, swift-off  PasswordImport.swift with the project's bindings,
#                        with and without VULTI_RUST
# The helpers PasswordImport.swift calls live in files that need the whole app;
# those are cut out of the same commit's sources, unchanged.
# The Kotlin switch is a system property (RustCore.kt in src/rust/off).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="$1"; commit="$2"
clone="${VULTI_CLONE:-${VULTI_REPO:-$(git -C "$(dirname "$0")" rev-parse --show-toplevel)/../vulti}}"
src="$out/src"
rm -rf "$src" "$out/gen"
mkdir -p "$src" "$out/gen"
git -C "$clone" archive "$commit" | tar -x -C "$src"
(cd "$src" && . scripts/env.sh && CARGO_TARGET_DIR="$out/target" cargo build --offline --release -j 6 -p vulti-ffi)
cp "$out/target/release/libvulti_ffi.dylib" "$out/target/release/libvulti_ffi.a" "$out/"
kt="$src/android/vault/src"
sw="$src/apple/Shared/Core"
when=before; grep -q "func toSave" "$sw/PasswordImport.swift" && when=after

# cut_out FILE START: from the one line that begins with START to the line
# that closes it at START's own indent; that line alone when it opens nothing.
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
  echo "import Foundation"
  for t in "enum Sites {" "enum RustCore {" "enum SitesBefore {" "private final class RootCache" "private final class LabelCache"; do
    cut_out "$sw/QuickTier.swift" "$t"
  done
  echo "enum EntryList {"
  for f in rootKey new loginPage; do cut_out "$sw/EntryList.swift" "    static func $f("; done
  echo "}"
  echo "enum VaultOps {"
  for f in now newId; do cut_out "$sw/VaultOps.swift" "    static func $f("; done
  echo "}"
  echo "enum Wire {"
  for f in hex random; do cut_out "$sw/Wire.swift" "    static func $f("; done
  echo "}"
} > "$out/gen/Core.swift"

jna="${VB_JNA:-$clone/bindings/kotlin-smoke/lib/jna-5.17.0.jar}"
kotlinc -nowarn -jvm-target 17 -include-runtime -cp "$jna" -d "$out/kotlin.jar" \
  "$src/bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt" "$kt"/main/java/com/vulti/engine/*.kt "$kt"/rust/off/*.kt "$here/kotlin/Main.kt" "$here/kotlin/$when/Save.kt" &
a=$!
for m in on off; do
  flag=; [ $m = on ] && flag="-DVULTI_RUST"
  swiftc -O -wmo $flag -swift-version 5 -suppress-warnings -target arm64-apple-macosx14.0 -module-name Runner -o "$out/swift-$m" \
    -I "$src/bindings/swift" -Xcc -fmodule-map-file="$src/bindings/swift/vulti_ffiFFI.modulemap" \
    "$sw/PasswordImport.swift" "$out/gen/Core.swift" "$here/swift/tr.swift" "$here/swift/$when/save.swift" "$here/swift/main.swift" "$src/bindings/swift/vulti_ffi.swift" \
    "$out/libvulti_ffi.a" -framework Security -framework CoreFoundation -framework SystemConfiguration
done
wait $a
