#!/bin/sh
# agent269.sh <checkout of vultisig/vulti at v26.9> <core .so of it> <libtailcat.so, or ""> <jmdns.jar> <slf4j.jar> <out folder>: the released vulti-agent as it ships, mDNS and tailcat in it.
set -eu
here=$(cd "$(dirname "$0")" && pwd); v=$1 core=$2 tc=$3 jm=$4 sl=$5; mkdir -p "$6/gen" "$6/res"; out=$(cd "$6" && pwd); jna=${JNA:-/opt/vt/jna-5.17.0.jar}
d=$v/desktop/src/main/kotlin/com/vulti/desktop e=$v/android/vault/src/main/java/com/vulti/engine
# As harness-agent-net/kotlin/build.sh: of the development platform its keys and secret files alone.
awk '/^ \* The person at the keyboard/ { exit } { print }' "$d/platform/dev/DevPlatform.kt" |
  sed -E -e '$d' -e '/^import com.vulti.desktop.platform\.(Accounts|BrowserTarget|Platform|UserCheck)$/d' -e '/^import com.sun.jna/d' > "$out/gen/Dev.kt"
{ echo "package com.vulti.desktop.platform"; echo "import com.vulti.engine.say"; echo "import com.vulti.engine.shown"; echo "import uniffi.vulti_ffi.DeviceKeyProvider"
  for x in "enum class KeyProtection" "interface DeviceKey " "interface SecretStore " "interface UserCheck "; do
    awk -v start="$x" '!on && index($0, start) == 1 { on = 1; found = 1 } on { print; if ($0 ~ /^}/ || $0 ~ /}$/ && $0 ~ /^enum/) exit } END { if (!found) exit 1 }' "$d/platform/Platform.kt"
  done; } > "$out/gen/Platform.kt"
cp "$core" "$out/libvulti_ffi.so"; [ -z "$tc" ] || cp "$tc" "$out/"; cp "$jna" "$out/jna.jar"; cp "$jm" "$out/jmdns.jar"; cp "$sl" "$out/slf4j.jar"; printf 26.9 > "$out/res/vulti-version.txt"
on=$(ls "$v"/android/vault/src/rust/on/*.kt 2>/dev/null || true)
JAVA_OPTS=-Xmx3g kotlinc -nowarn -jvm-target 17 -include-runtime -cp "$jna:$jm" -d "$out/agent.jar" "$out/gen" "$v/bindings/kotlin/uniffi" "$e" $on "$d/agent" "$d"/core/DesktopStore.kt "$d"/core/Fs.kt "$d"/core/Mdns.kt "$d"/platform/common/Ec.kt "$d"/platform/common/SoftKeys.kt "$d"/platform/common/KeyWindow.kt
printf '#!/bin/sh\nd=%s\nunset JAVA_TOOL_OPTIONS _JAVA_OPTIONS; export LC_ALL=C.UTF-8\nexec %s/bin/java -Xmx300m -Djna.library.path=$d ${AGENT_OPTS:-} -cp $d/agent.jar:$d/jna.jar:$d/jmdns.jar:$d/slf4j.jar:$d/res com.vulti.desktop.agent.AgentMainKt "$@"\n' "$out" "$JAVA_HOME" > "$out/vulti-agent"; chmod +x "$out/vulti-agent"
