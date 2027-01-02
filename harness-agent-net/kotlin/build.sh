#!/bin/bash
# Builds $1/agent.jar: the whole original vulti-agent as it is in the commit
# AGENT_COMMIT names, over the real core (libvulti_ffi.dylib, built from the
# same commit; its folder is $2). Only Mdns.kt is
# replaced. No tailcat or iroh library is put beside it, so it finds neither.
# Reads the clone, writes only under $1. Needs JNA in Gradle's cache, or VB_JNA,
# its jar. Off macOS the core is libvulti_ffi.so.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$1"
out="$(cd "$1" && pwd)"
core="$(cd "$2" && pwd)"
src="$out/kotlin-src"
rm -rf "$src"
mkdir -p "$src/gen" "$out/res"
clone="${VULTI_CLONE:-/Users/dev/Dev/Vulti/vulti}"
engine=android/vault/src/main/java/com/vulti/engine
desktop=desktop/src/main/kotlin/com/vulti/desktop
commit=$(cat "$here/../AGENT_COMMIT")
# Released versions have no src/rust.
rust=; ! git -C "$clone" cat-file -e "$commit:android/vault/src/rust" 2> /dev/null || rust=android/vault/src/rust
git -C "$clone" archive "$commit" $engine $rust bindings/kotlin $desktop | tar -x -C "$src"
# The agent takes its keys and its secret files out of the file of the whole
# development platform: the part up to them, with the imports it does not use left out.
awk '/^ \* The person at the keyboard/ { exit } { print }' "$src/$desktop/platform/dev/DevPlatform.kt" |
  sed -E -e '$d' -e '/^import com.vulti.desktop.platform\.(Accounts|BrowserTarget|Platform|UserCheck)$/d' -e '/^import com.sun.jna/d' > "$src/gen/Dev.kt"
{
  echo "package com.vulti.desktop.platform"
  echo "import com.vulti.engine.say"
  echo "import com.vulti.engine.shown"
  echo "import uniffi.vulti_ffi.DeviceKeyProvider"
  for d in "enum class KeyProtection" "interface DeviceKey " "interface SecretStore " "interface UserCheck "; do
    awk -v start="$d" '!on && index($0, start) == 1 { on = 1; found = 1 } on { print; if ($0 ~ /^}/ || $0 ~ /}$/ && $0 ~ /^enum/) exit } END { if (!found) exit 1 }' "$src/$desktop/platform/Platform.kt"
  done
} > "$src/gen/Platform.kt"
jna="${VB_JNA:-$(find "$HOME/.gradle/caches/modules-2/files-2.1/net.java.dev.jna/jna/5.17.0" -name jna-5.17.0.jar | head -1)}"
lib=so
[ "$(uname -s)" != Darwin ] || lib=dylib
cp "$jna" "$out/jna.jar"
cp "$core/libvulti_ffi.$lib" "$out/"
printf 9.8.7 > "$out/res/vulti-version.txt"
export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk@17}"
kotlinc -nowarn -jvm-target 17 -include-runtime -cp "$jna" -d "$out/agent.jar" \
  "$src/gen" "$src/bindings/kotlin/uniffi" "$src/$engine" ${rust:+"$src/$rust/${VULTI_RUST:-off}"} "$src/$desktop/agent" \
  "$src/$desktop"/core/{DesktopStore,Fs}.kt "$src/$desktop"/platform/common/{Ec,SoftKeys,KeyWindow}.kt \
  "$here"/*.kt
