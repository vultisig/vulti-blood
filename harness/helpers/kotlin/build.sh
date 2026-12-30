#!/bin/bash
# Builds $1/agent.jar: Vulti's remote agent as it is in the commit AGENT_COMMIT
# names, over the stand-ins here. The sources are read out of the clone with
# `git archive`; small declarations from files that need the whole app are cut
# out of them, unchanged. Writes only under $1.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="$1"
src="$out/kotlin-src"
rm -rf "$src"
mkdir -p "$src/gen"
clone="${VULTI_CLONE:-${VULTI_REPO:-$(git -C "$(dirname "$0")" rev-parse --show-toplevel)/../vulti}}"
engine=android/vault/src/main/java/com/vulti/engine
agent=desktop/src/main/kotlin/com/vulti/desktop/agent
fs=desktop/src/main/kotlin/com/vulti/desktop/core/Fs.kt
git -C "$clone" archive "$(cat "$here/../AGENT_COMMIT")" $engine $agent $fs | tar -x -C "$src"

# cut FILE START: the declaration whose one line begins with START, to its close.
cut_out() {
  awk -v start="$2" -v file="$1" '
    !on && index($0, start) == 1 {
      found++; print
      if ($0 ~ /[{(]$/) on = 1; else print ""
      next
    }
    on { print; if ($0 ~ /^}/) { on = 0; print "" } }
    END { if (found != 1) { print "build: " found+0 " of \"" start "\" in " file > "/dev/stderr"; exit 1 } }' "$1"
}
{
  echo "package com.vulti.engine"
  echo "import java.util.Base64"
  cut_out "$src/$engine/Wire.kt" "open class ProtocolException("
  cut_out "$src/$engine/Wire.kt" "object B64 {"
  cut_out "$src/$engine/Wire.kt" "fun hex("
  cut_out "$src/$engine/AutoSync.kt" "data class MyAsk("
  cut_out "$src/$engine/AskFirst.kt" "const val LOGIN_ASK_MAX ="
  cut_out "$src/$engine/AskFirst.kt" "const val LOGIN_ASK_REASON_MAX ="
  cut_out "$src/$engine/AskFirst.kt" "const val SECRET_KIND ="
  cut_out "$src/$engine/AskFirst.kt" "data class MyLoginAsk("
  cut_out "$src/$engine/AskFirst.kt" "interface GrantStore {"
} > "$src/gen/Engine.kt"
JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk@17}" kotlinc -nowarn -jvm-target 17 -include-runtime -d "$out/agent.jar" \
  "$src/$agent"/{RemoteAgent,AgentMcp,AgentSaves,SealedGrants}.kt "$src/$fs" "$src/$engine/Json.kt" "$src/gen/Engine.kt" "$here"/*.kt
