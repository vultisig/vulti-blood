#!/bin/bash
# build-runners.sh OUT CDYLIB [released]
# Builds the reference runners into $1:
#   kotlin.jar   the Kotlin engine's site functions
#   swift        the Swift `Sites`
#   core.dylib   vulti-core's normalize_host for both ($2, the cdylib)
# The functions are cut out of the sources at the commit APPS_COMMIT names,
# read out of the clone with `git archive`: unchanged, never edited. Writes
# only under $1. With `released`, at the commit RELEASED_COMMIT names, and the
# runners give what those apps store.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="$1"; core="$2"; released="${3:-}"
commit="$here/APPS_COMMIT"; main=Main.kt; flag=()
if [ -n "$released" ]; then commit="$here/RELEASED_COMMIT"; main=Released.kt; flag=(-D RELEASED); fi
clone="${VULTI_CLONE:-${VULTI_REPO:-$(git -C "$(dirname "$0")" rev-parse --show-toplevel)/../vulti}}"
src="$out/src"
rm -rf "$src"
mkdir -p "$src" "$out/gen"
git -C "$clone" archive "$(cat "$commit")" android/vault/src/main/java/com/vulti/engine apple/Shared/Core | tar -x -C "$src"
kt="$src/android/vault/src/main/java/com/vulti/engine"
sw="$src/apple/Shared/Core"
cp "$core" "$out/core.dylib.new"
install_name_tool -id "$out/core.dylib" "$out/core.dylib.new" 2>/dev/null
codesign -f -s - "$out/core.dylib.new" 2>/dev/null
mv "$out/core.dylib.new" "$out/core.dylib"

# cut_out FILE START: from the one line that begins with START to the line
# that closes it at START's own indent; that line alone when it opens nothing;
# with it the lines a `=` body goes on over.
cut_out() {
  awk -v start="$2" -v file="$1" '
    more && /^ +\./ { print; next }
    more { more = 0; print "" }
    !on && index($0, start) == 1 {
      found++; print
      match($0, /^ */); indent = RLENGTH
      if ($0 ~ /=$/) { getline; print; print ""; next }
      if ($0 ~ /\{$/ || $0 ~ /[,(]$/) { on = 1 } else more = 1
      next
    }
    on { print; match($0, /^ */); if (RLENGTH == indent && $0 ~ /^ *\}/) { on = 0; print "" } }
    END { if (found != 1) { print "build-runners: " found+0 " of \"" start "\" in " file > "/dev/stderr"; exit 1 } }' "$1"
}

{
  echo "package com.vulti.engine"
  echo "import uniffi.vulti_ffi.VultiException"
  echo "import uniffi.vulti_ffi.normalizeHost"
  cut_out "$kt/PasswordImport.kt" "object Sites {"
  for f in siteToHost sharedAddress getQuery isBareName fullSite siteKey; do cut_out "$kt/Quick.kt" "fun $f("; done
  cut_out "$kt/ListModel.kt" "private val roots"
  for f in withoutWww shownSite rootName rootSiteKey; do cut_out "$kt/ListModel.kt" "fun $f("; done
} > "$out/gen/Engine.kt"

{
  echo "import Foundation"
  cut_out "$sw/QuickTier.swift" "enum Sites {"
  cut_out "$sw/QuickTier.swift" "private final class RootCache"
  echo "enum EntryList {"
  cut_out "$sw/EntryList.swift" "    static func rootKey("
  echo "}"
} > "$out/gen/Core.swift"

jna="${VB_SITES_JNA:-$clone/bindings/kotlin-smoke/lib/jna-5.17.0.jar}"
kotlinc -nowarn -jvm-target 17 -include-runtime -cp "$jna" -d "$out/kotlin.jar" "$out/gen/Engine.kt" "$here/kotlin/ffi.kt" "$here/kotlin/$main" &
a=$!
swiftc -O ${flag[@]+"${flag[@]}"} -swift-version 5 -suppress-warnings -module-name Runner -o "$out/swift" "$out/gen/Core.swift" "$here/swift/main.swift" "$out/core.dylib"
wait $a
