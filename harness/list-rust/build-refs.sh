#!/bin/sh
# Builds the two reference runners into $1 (default:
# target/m-listmodel/refs-<commit>) from the apps' unmodified
# sources at one commit of Vulti (APPS_COMMIT), taken out of the
# local clone with `git archive`: no worktree is read or written, and what
# runs is what the commit holds. Offline. src/refs.rs runs this when the
# runners are missing.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(dirname "$(dirname "$here")")
REPO=${VULTI_REPO:-$(git -C "$(dirname "$0")" rev-parse --show-toplevel)/../vulti}
JNA=${VB_JNA:-$REPO/bindings/kotlin-smoke/lib/jna-5.17.0.jar}
apps=${VB_APPS_COMMIT:-$(cat "$here/APPS_COMMIT")}
R=${1:-$root/target/m-listmodel/refs-$(printf %.8s "$apps")}
for t in git cargo kotlinc swiftc; do
  command -v $t > /dev/null || { echo "build-refs: $t is not installed" >&2; exit 1; }
done
[ -f "$JNA" ] || { echo "build-refs: no JNA at $JNA (VB_JNA)" >&2; exit 1; }
W=$R/src
mkdir -p "$W" "$R/mod"
(cd "$REPO" && git archive "$apps" Cargo.toml Cargo.lock crates bindings/kotlin bindings/swift i18n \
  android/vault/src/main/java/com/vulti/engine android/vault/src/rust apple/Shared/Core) | tar x -C "$W"

# The core, from the same commit's files.
if [ ! -f "$R/libvulti_ffi.a" ]; then
  (cd "$W" && CARGO_TARGET_DIR=$R/core cargo build --release --offline --locked -p vulti-ffi)
  cp "$R/core/release/libvulti_ffi.dylib" "$R/core/release/libvulti_ffi.a" "$R/"
fi

# Kotlin: the whole engine and the UniFFI bindings.
printf '%s' "$JNA" > "$R/jna-path"
kotlinc "$W/bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt" "$W"/android/vault/src/main/java/com/vulti/engine/*.kt "$W"/android/vault/src/rust/on/*.kt \
  -nowarn -jvm-target 17 -cp "$JNA" -include-runtime -d "$R/engine.jar"
kotlinc "$here/kotlin/Runner.kt" -nowarn -jvm-target 17 -cp "$R/engine.jar:$JNA" -d "$R/runner.jar"

# Swift: the three files whole; from QuickTier.swift and VaultOps.swift (the
# locked tier and the sealed log, which need the keychain) only the
# declarations the list uses, cut out as they stand.
cp "$W/bindings/swift/vulti_ffiFFI.h" "$R/mod/"
cp "$W/bindings/swift/vulti_ffiFFI.modulemap" "$R/mod/module.modulemap"
C=$W/apple/Shared/Core
{
  echo "import Foundation"
  sed -n '/^enum Sites {$/,/^}$/p' "$C/QuickTier.swift"
  for d in 'enum RustCore' 'enum SitesBefore' 'private final class RootCache' 'final class LabelCache' 'private final class LabelCache'; do sed -n "/^$d/,/^}$/p" "$C/QuickTier.swift"; done
  sed -n '/^extension Entry {$/,/^}$/p' "$C/QuickTier.swift"
  echo "enum VaultOps {"
  sed -n '/^    static func now() -> UInt64/p' "$C/VaultOps.swift"
  # Stand-in: a new entry's id (random in the app); the list never makes one.
  echo '    static func newId() -> String { "" }'
  echo "}"
} > "$R/cut.swift"
swiftc -O -D VULTI_RUST -swift-version 5 -suppress-warnings -I "$R/mod" "$here/swift/main.swift" "$R/cut.swift" \
  "$C/EntryList.swift" "$C/Items.swift" "$C/Words.swift" "$W/bindings/swift/vulti_ffi.swift" \
  "$R/libvulti_ffi.a" -framework Security -framework SystemConfiguration -o "$R/runner-swift"
ls -l "$R/runner.jar" "$R/engine.jar" "$R/runner-swift"
