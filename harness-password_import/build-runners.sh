#!/bin/bash
# Builds the reference runners into $1:
#   kotlin.jar      PasswordImport.kt, unmodified, from its own path
#   documented.jar  the same with one line changed (below)
#   swift           PasswordImport.swift, unmodified, from its own path
#   core.dylib      vulti-core's answers for their stand-ins ($2, the cdylib)
# The small helpers both files call live in files that need the whole app;
# those are cut out of the worktree's sources here, unchanged, never edited.
# Reads the worktree; writes only under $1.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="$1"; core="$2"
src="${VB_PI_SOURCES:-/Users/dev/Dev/Vulti/worktrees/usage-overflow}"
kt="$src/android/vault/src/main/java/com/vulti/engine"
sw="$src/apple/Shared/Core"
mkdir -p "$out/gen"
cp "$core" "$out/core.dylib.new"
install_name_tool -id "$out/core.dylib" "$out/core.dylib.new" 2>/dev/null
codesign -f -s - "$out/core.dylib.new" 2>/dev/null
mv "$out/core.dylib.new" "$out/core.dylib"

# cut FILE START: from the one line that begins with START to the first line
# after it that closes at START's own indent, or that line alone when what it
# opens is closed on it (or the next line, for a `=` body).
cut_out() {
  awk -v start="$2" -v file="$1" '
    !on && index($0, start) == 1 {
      found++; print
      match($0, /^ */); indent = RLENGTH
      if ($0 ~ /=$/) { getline; print; print ""; next }
      if ($0 ~ /\{$/ || $0 ~ /[,(]$/) { on = 1 } else print ""
      next
    }
    on { print; match($0, /^ */); if (RLENGTH == indent && $0 ~ /^ *\}/) { on = 0; print "" } }
    END { if (found != 1) { print "build-runners: " found+0 " of \"" start "\" in " file > "/dev/stderr"; exit 1 } }' "$1"
}

{
  echo "package com.vulti.engine"
  echo "import java.security.SecureRandom"
  echo "import uniffi.vulti_ffi.normalizeHost"
  cut_out "$kt/Words.kt" "fun shown("
  cut_out "$kt/Wire.kt" "open class ProtocolException("
  cut_out "$kt/Wire.kt" "fun hex("
  cut_out "$kt/VaultSession.kt" "fun nowSeconds("
  cut_out "$kt/VaultSession.kt" "fun newEntryId("
  cut_out "$kt/ListModel.kt" "fun withoutWww("
  cut_out "$kt/ListModel.kt" "private val roots"
  cut_out "$kt/ListModel.kt" "fun shownSite("
  cut_out "$kt/ListModel.kt" "fun rootSiteKey("
} > "$out/gen/Engine.kt"

{
  echo "import Foundation"
  cut_out "$sw/QuickTier.swift" "enum Sites {"
  cut_out "$sw/QuickTier.swift" "private final class RootCache"
  echo "enum EntryList {"
  cut_out "$sw/EntryList.swift" "    static func rootKey("
  cut_out "$sw/EntryList.swift" "    static func new("
  cut_out "$sw/EntryList.swift" "    static func loginPage("
  echo "}"
  echo "enum VaultOps {"
  cut_out "$sw/VaultOps.swift" "    static func now("
  cut_out "$sw/VaultOps.swift" "    static func newId("
  echo "}"
  echo "enum Wire {"
  cut_out "$sw/Wire.swift" "    static func hex("
  cut_out "$sw/Wire.swift" "    static func random("
  echo "}"
} > "$out/gen/Core.swift"

# The Kotlin with the documentation's answer for a Keeper password
# (blood/password_import/DIFFERENCES.md): the column as it is, not trimmed first.
old="return ImportRow(cell(1), cell(4), cell(2), cell(3).trim('\\\\r', '\\\\n'), notes, otp)"
new="return ImportRow(cell(1), cell(4), cell(2), row.getOrNull(3).orEmpty().trim('\\\\r', '\\\\n'), notes, otp)"
mkdir -p "$out/gen/documented"
awk -v old="$old" -v new="$new" '
  { i = index($0, old); if (i) { n++; $0 = substr($0, 1, i - 1) new substr($0, i + length(old)) } print }
  END { if (n != 1) { print "build-runners: the Keeper line is not there once" > "/dev/stderr"; exit 1 } }' \
  "$kt/PasswordImport.kt" > "$out/gen/documented/PasswordImport.kt"

jna="${VB_PI_JNA:-/Users/dev/Dev/Vulti/vulti-new/bindings/kotlin-smoke/lib/jna-5.17.0.jar}"
kotlin() { # jar, PasswordImport.kt
  kotlinc -nowarn -jvm-target 17 -include-runtime -cp "$jna" -d "$out/$1" \
    "$2" "$out/gen/Engine.kt" "$here/kotlin/ffi.kt" "$here/kotlin/Main.kt"
}
kotlin kotlin.jar "$kt/PasswordImport.kt" &
a=$!
kotlin documented.jar "$out/gen/documented/PasswordImport.kt" &
b=$!
swiftc -O -swift-version 5 -suppress-warnings -module-name Runner -o "$out/swift" \
  "$sw/PasswordImport.swift" "$out/gen/Core.swift" "$here/swift/Standins.swift" "$here/swift/main.swift" "$out/core.dylib"
wait $a
wait $b
