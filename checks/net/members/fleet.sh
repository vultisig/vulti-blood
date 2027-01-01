#!/bin/sh
# fleet.sh <v26.9 checkout> <core .so> <libtailcat.so> <jmdns.jar> <slf4j.jar> <out folder>: one released device in a process of its own (Fleet.kt), its engine as it ships but for the keys, which are software.
set -eu
here=$(cd "$(dirname "$0")" && pwd); v=$1; mkdir -p "$6/t"; out=$(cd "$6" && pwd); jna=${JNA:-/opt/vt/jna-5.17.0.jar}; d=$v/desktop/src/main/kotlin/com/vulti/desktop/core/Mdns.kt
# The engine test's device, with the app's own mDNS in the place of the test's network in memory.
sed -e 's/net\.syncAdvertiser()/com.vulti.desktop.core.JmdnsSyncAdvertiser()/' -e 's/net\.syncBrowser(name)/com.vulti.desktop.core.JmdnsSyncBrowser()/' -e 's/net\.finder/com.vulti.desktop.core.JmdnsHubFinder()/' -e 's/net\.advertiser()/com.vulti.desktop.core.JmdnsAdvertiser()/' "$v/android/engine-test/Harness.kt" > "$out/t/Harness.kt"
[ "$(grep -c 'com.vulti.desktop.core.Jmdns' "$out/t/Harness.kt")" = 2 ] || { echo "fleet: the harness is not as expected" >&2; exit 1; }
cp "$2" "$out/libvulti_ffi.so"; cp "$3" "$out/"; cp "$jna" "$out/jna.jar"; cp "$4" "$out/jmdns.jar"; cp "$5" "$out/slf4j.jar"
on=$(ls "$v"/android/vault/src/rust/on/*.kt 2>/dev/null || true); tests=$(ls "$v"/android/engine-test/*.kt | grep -v /Harness.kt)
JAVA_OPTS=-Xmx3g kotlinc -nowarn -jvm-target 17 -include-runtime -cp "$jna:$4" -d "$out/fleet.jar" "$v/bindings/kotlin/uniffi" "$v/android/vault/src/main/java/com/vulti/engine" $on $tests "$out/t/Harness.kt" "$d" "$here/Fleet.kt"
printf '#!/bin/sh\nd=%s\nunset JAVA_TOOL_OPTIONS _JAVA_OPTIONS; export LC_ALL=C.UTF-8\nexec %s/bin/java -Xmx400m -Djna.library.path=$d -cp $d/fleet.jar:$d/jna.jar:$d/jmdns.jar:$d/slf4j.jar FleetKt "$@"\n' "$out" "$JAVA_HOME" > "$out/fleet"; chmod +x "$out/fleet"
