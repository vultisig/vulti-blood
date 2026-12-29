#!/bin/sh
# Check Android and Wear Java hosts, DEX and resource tables by default.
# Optional --unsigned-fixture or --unsigned LIBAPP.so WORDS checks a temporary
# arm64 ZIP. There is no signing or installation step.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
preview=$here/../../watch/wear-preview
ws=${1:?workspace made by android/ui_shell/workspace.sh}
d=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/android-sdk.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
sdk=${ANDROID_HOME:?Android SDK with platform 36}
pf=$sdk/platforms/android-36/android.jar
bt=$sdk/build-tools/${BUILD_TOOLS_VERSION:-36.0.0}
test -f "$pf" && test -x "$bt/aapt2" && test -f "$bt/lib/d8.jar" || { echo "Missing Android platform or build tools" >&2; exit 1; }
run_java() { java -XX:ActiveProcessorCount=1 -Xmx512m "$@"; }

unsigned() {
    python3 "$here/tests/unsigned.py" "$1" "$ws" "$d" "$bt" "$2" "$3" "$4"
}
if [ "$#" -gt 2 ]; then
    test "$#" -le 5 || { echo 'Use --unsigned-fixture or --unsigned LIBAPP.so WORDS' >&2; exit 1; }
    unsigned inputs "$3" "${4:-}" "${5:-}"
fi

classes=$d/classes
mkdir -p "$classes" "$d/test" "$d/wear-res"
# Use the workspace's own BloodView revision for both hosts.
find "$here/java" "$preview/java" "$ws/pkg/ui/android/java" -name '*.java' -print0 |
    xargs -0 java -XX:ActiveProcessorCount=1 -Xmx512m -m jdk.compiler/com.sun.tools.javac.Main -nowarn -encoding UTF-8 -source 17 -target 17 -cp "$pf" -d "$classes"
run_java -m jdk.compiler/com.sun.tools.javac.Main -nowarn -encoding UTF-8 -source 17 -target 17 -cp "$classes:$pf" -d "$d/test" "$here/tests/FormTest.java"
run_java -ea -cp "$d/test:$classes:$pf" com.vulti.blood.FormTest
python3 "$here/tests/jni.py" "$classes" "$ws/app/android"

check_host() {
    host=$1
    out=$d/$host
    mkdir -p "$out"
    "$bt/aapt2" compile --dir "$2" -o "$out/res.zip"
    "$bt/aapt2" link -o "$out/resources.ap_" -I "$pf" --manifest "$3" "$out/res.zip"
    run_java -cp "$bt/lib/d8.jar" com.android.tools.r8.D8 --release --lib "$pf" --min-api "$4" --output "$out" \
        "$classes/org/bloodlang/ui/"*.class "$classes/$5/"*.class
    test -s "$out/classes.dex" && test -s "$out/resources.ap_" || { echo "Missing $host DEX or resource table" >&2; exit 1; }
    printf '%s, unsigned DEX %s bytes, linked resources and manifest %s bytes\n' \
        "$host" "$(wc -c < "$out/classes.dex")" "$(wc -c < "$out/resources.ap_")"
}
resources=$here
if [ "$#" -gt 2 ]; then
    unsigned resources "$3" "${4:-}" "${5:-}"
    resources=$d/localized
fi
check_host phone "$resources/res" "$resources/AndroidManifest.xml" 31 com/vulti/blood
# Dynamic symbol lookup bypasses resource checks at link time.
for symbol in chevron_right_2 wand_and_stars_inverse; do
    "$bt/aapt2" dump xmltree --file "res/drawable/symbol_$symbol.xml" "$d/phone/resources.ap_" | grep ':pathData(' >/dev/null || {
        echo "Missing Android symbol $symbol" >&2
        exit 1
    }
done
check_host wear-preview "$d/wear-res" "$preview/AndroidManifest.xml" 28 org/vulti/watchpreview
if [ "$#" -gt 2 ]; then unsigned check "$3" "${4:-}" "${5:-}"; fi
