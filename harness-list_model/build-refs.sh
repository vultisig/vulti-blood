#!/bin/sh
# Builds the two reference runners into target/m-list_model/refs from the
# apps' unmodified sources in the pinned worktree (read only) and the core at
# the pin. Offline. Nothing is written outside this repo's target/.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(dirname "$here")
W=${VULTI_WORKTREE:-/Users/dev/Dev/Vulti/worktrees/usage-overflow}
REPO=${VULTI_REPO:-/Users/dev/Dev/Vulti/vulti-new}
JNA=${VB_JNA:-$REPO/bindings/kotlin-smoke/lib/jna-5.17.0.jar}
pin=336499a3f89d4d6bc3a84789e0e01a0dee2b19cf
T=$root/target/m-list_model
R=$T/refs
mkdir -p "$R/mod"

# The core, from the pinned commit's files.
if [ ! -f "$R/libvulti_ffi.dylib" ]; then
  mkdir -p "$T/vulti-src"
  (cd "$REPO" && git archive $pin Cargo.toml Cargo.lock crates) | tar x -C "$T/vulti-src"
  (cd "$T/vulti-src" && CARGO_TARGET_DIR=$T cargo build --release --offline --locked -p vulti-ffi)
  cp "$T/release/libvulti_ffi.dylib" "$T/release/libvulti_ffi.a" "$R/"
fi

# Kotlin: the whole engine and the UniFFI bindings, from where they are.
printf '%s' "$JNA" > "$R/jna-path"
if [ ! -f "$R/engine.jar" ]; then
  kotlinc "$W/bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt" "$W"/android/vault/src/main/java/com/vulti/engine/*.kt \
    -nowarn -cp "$JNA" -include-runtime -d "$R/engine.jar"
fi
kotlinc "$here/kotlin/Runner.kt" -nowarn -cp "$R/engine.jar:$JNA" -d "$R/runner.jar"

# Swift: the three files whole; from QuickTier.swift and VaultOps.swift (the
# locked tier and the sealed log, which need the keychain) only the
# declarations the list uses, cut out as they stand.
cp "$W/bindings/swift/vulti_ffiFFI.h" "$R/mod/"
cp "$W/bindings/swift/vulti_ffiFFI.modulemap" "$R/mod/module.modulemap"
C=$W/apple/Shared/Core
{
  echo "import Foundation"
  sed -n '/^enum Sites {$/,/^}$/p' "$C/QuickTier.swift"
  sed -n '/^private final class RootCache/,/^}$/p' "$C/QuickTier.swift"
  sed -n '/^extension Entry {$/,/^}$/p' "$C/QuickTier.swift"
  echo "enum VaultOps {"
  sed -n '/^    static func now() -> UInt64/p' "$C/VaultOps.swift"
  # Stand-in: a new entry's id (random in the app); the list never makes one.
  echo '    static func newId() -> String { "" }'
  echo "}"
} > "$R/cut.swift"
swiftc -O -swift-version 5 -suppress-warnings -I "$R/mod" "$here/swift/main.swift" "$R/cut.swift" \
  "$C/EntryList.swift" "$C/Items.swift" "$C/Words.swift" "$W/bindings/swift/vulti_ffi.swift" \
  "$R/libvulti_ffi.a" -framework Security -framework SystemConfiguration -o "$R/runner-swift"
ls -l "$R/runner.jar" "$R/engine.jar" "$R/runner-swift"
