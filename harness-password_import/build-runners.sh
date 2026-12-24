#!/bin/bash
# Builds the reference runners into $1:
#   kotlin.jar      PasswordImport.kt, the file the app ships
#   swift           PasswordImport.swift, the same
#   swift-exact     not a reference: the Swift with the two functions of its
#                   `Sites` that compare whole visible characters made to
#                   compare code points, to show that they are why the apps
#                   part where they do (DIFFERENCES.md)
#   core.dylib      vulti-core's answers for their stand-ins ($2, the cdylib)
# Both as they are in the commit APPS_COMMIT names (Vulti's branch
# harden-apps), read out of the clone with `git archive`. The small helpers
# they call live in files that need the whole app; those are cut out of the
# same commit's sources here, unchanged, never edited. Writes only under $1.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="$1"; core="$2"
clone="${VULTI_CLONE:-/Users/dev/Dev/Vulti/vulti-new}"
src="$out/src"
rm -rf "$src"
mkdir -p "$src"
git -C "$clone" archive "$(cat "$here/APPS_COMMIT")" android/vault/src/main/java/com/vulti/engine apple/Shared/Core | tar -x -C "$src"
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

jna="${VB_PI_JNA:-/Users/dev/Dev/Vulti/vulti-new/bindings/kotlin-smoke/lib/jna-5.17.0.jar}"
kotlinc -nowarn -jvm-target 17 -include-runtime -cp "$jna" -d "$out/kotlin.jar" \
  "$kt/PasswordImport.kt" "$out/gen/Engine.kt" "$here/kotlin/ffi.kt" "$here/kotlin/Main.kt" &
a=$!
mkdir -p "$out/gen/exact"
awk '
  /private var map: \[String: String\]/ { sub(/\[String: String\]/, "[Data: String]"); n++ }
  /map\[k\]/ { sub(/map\[k\]/, "map[Data(k.utf8)]"); n++ }
  /guard h.hasPrefix\("www."\), h.dropFirst\(4\).contains\("."\)/ {
    print "        let u = host.unicodeScalars.dropFirst(4)"
    print "        guard h.utf8.starts(with: \"www.\".utf8), u.contains(\".\") else { return host }"; n++; next }
  /return String\(host.dropFirst\(4\)\)/ { print "        return string(u)"; n++; next }
  { print }
  END { if (n != 5) { print "build-runners: " n+0 " of the 5 lines of Sites" > "/dev/stderr"; exit 1 } }' \
  "$out/gen/Core.swift" > "$out/gen/exact/Core.swift"
swift() { # program, Core.swift
  swiftc -O -swift-version 5 -suppress-warnings -module-name Runner -o "$out/$1" \
    "$sw/PasswordImport.swift" "$2" "$here/swift/Standins.swift" "$here/swift/main.swift" "$out/core.dylib"
}
swift swift-exact "$out/gen/exact/Core.swift" &
b=$!
swift swift "$out/gen/Core.swift"
wait $a
wait $b
