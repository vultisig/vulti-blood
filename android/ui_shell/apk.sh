#!/bin/sh
# apk.sh LIBAPP.so OUT.apk      the library, the toolkit's View and Main.java as an app to install, signed with a key made here. A TEST BUILD: its screens can be
# pictured and it can be debugged. Without Gradle: javac, d8 and aapt2 of the SDK. Needs ANDROID_HOME, ANDROID_NDK_HOME, BLOOD_SRC, and WORDS,
# the app's i18n/words, for more than English.
# apk.sh --release VERSION BUILD LIBAPP.so OUT.apk|OUT.aab  The same build under the app's own name and id (VULTI_ANDROID_ID), as an APK or as the bundle
# that Play takes (BUNDLETOOL=bundletool.jar), with the notices of the repository's root inside.
# apk.sh --sideload VERSION BUILD LIBAPP.so OUT.apk  Non-debuggable preview, with a persistent external signing identity.
set -eu
sideload=no release=no bundle=no
case "${1:-}" in --sideload|--release)
    [ "$#" = 5 ] || { echo "usage: apk.sh $1 VERSION BUILD LIBAPP.so OUT" >&2; exit 2; }
    [ "$1" = --sideload ] || release=yes
    sideload=yes; version=$2; build=$3; shift 3
    case "$version" in ''|*[!0-9.]*|.*|*.|*..*) echo "invalid version" >&2; exit 2;; esac
    case "$build" in ''|*[!0-9]*|0*) echo "invalid build number" >&2; exit 2;; esac
    [ "$build" -le 2100000000 ] || exit 2
    [ -z "${TEST_KEYS:-}${TEST_BROWSER:-}${EMULATOR:-}${APP_ID:-}${GIVEN_OUT:-}" ] && [ "${ABI:-arm64-v8a}" = arm64-v8a ] ||
        { echo "a build to give out is the normal arm64 device build without test overrides" >&2; exit 2; }
    : "${WORDS:?set WORDS}" "${VULTI_KEYSTORE:?set VULTI_KEYSTORE}" "${VULTI_ALIAS:?set VULTI_ALIAS}" "${VULTI_STORE_PASS_FILE:?set VULTI_STORE_PASS_FILE}"
    [ -r "$VULTI_KEYSTORE" ] && [ -r "$VULTI_STORE_PASS_FILE" ] || exit 2
    APP_ID=com.vulti.blood.preview name='Vulti Blood Preview'
    if [ "$release" = yes ]; then
        APP_ID=${VULTI_ANDROID_ID:-org.vulti.blood} name='Vulti Blood'
        printf '%s\n' "$APP_ID" | grep -Eqx '[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+' || { echo "invalid VULTI_ANDROID_ID" >&2; exit 2; }
    fi
    case "$2" in
        *.apk) ;;
        *.aab) [ "$release" = yes ] || { echo "a preview is an APK" >&2; exit 2; }
               bundle=yes; : "${BUNDLETOOL:?set BUNDLETOOL}"; [ -r "$BUNDLETOOL" ] || exit 2;;
        *) echo "OUT ends in .apk or .aab" >&2; exit 2;;
    esac;;
esac
here=$(cd "$(dirname "$0")" && pwd); so=$(realpath "$1"); mkdir -p "$(dirname "$2")"; out=$(realpath "$(dirname "$2")")/$(basename "$2")
. "$here/toolkit.sh"
bt=$(ls -d "$ANDROID_HOME"/build-tools/* | tail -n 1) pf=$(ls -d "$ANDROID_HOME"/platforms/android-3* | tail -n 1); w=$out.build abi=${ABI:-arm64-v8a}
if [ "$sideload" = yes ]; then
    w=$(mktemp -d)
    trap 'rm -rf "$w"' EXIT
    # Require the device ABI and 16 KiB-compatible native load segments.
    readelf=$(ls "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin/llvm-readelf)
    "$readelf" -h "$so" | grep -q 'Machine:.*AArch64'
    "$readelf" -lW "$so" | awk '/^ *LOAD / { n++; if ($NF != "0x4000" && $NF != "0x10000") exit 1 } END { if (!n) exit 1 }' ||
        { echo "the library is not made for 16 KiB pages" >&2; exit 1; }
else
    rm -rf "$w"
fi
mkdir -p "$w/c" "$w/lib/$abi"
src=$(find "$here/java" -name '*.java')
# APP_ID=...: another name, to have two side by side. TEST_KEYS=1: keys that lie open in a file, for a test vault that was made elsewhere.
[ -z "${TEST_KEYS:-}" ] || src="$(printf '%s\n' $src | grep -v /DeviceKeys.java) $here/emulator/keys/DeviceKeys.java"
# TEST_BROWSER=package:sha256: one more browser that AutoFill serves, in a test build alone, as the app's own debug build has it.
if [ -n "${TEST_BROWSER:-}" ]; then
    sed "s/Map.of(/new java.util.HashMap<>(Map.of(/; s/\(319b04\"))\);/\1) {{ put(\"${TEST_BROWSER%%:*}\", Set.of(\"${TEST_BROWSER##*:}\")); }};/" "$here/java/com/vulti/blood/Form.java" > "$w/Form.java"
    src="$(printf '%s\n' $src | grep -v /Form.java) $w/Form.java"
fi
stage_android_java "$w"
javac -nowarn -encoding UTF-8 -source 17 -target 17 -cp "$pf/android.jar" -d "$w/c" $src $(find "$w/$android_java" -name '*.java')
"$bt/d8" --release --lib "$pf/android.jar" --min-api 31 --output "$w" $(find "$w/c" -name '*.class')
"$(ls "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin/llvm-strip)" --strip-unneeded -o "$w/lib/$abi/libapp.so" "$so"
resources=$here
if [ -n "${WORDS:-}" ]; then
    python3 "$here/locales.py" "$WORDS" "$w"
    resources=$w/localized
fi
if [ "$release" = yes ]; then
    mkdir -p "$w/assets/licences"
    for f in LICENSE NOTICE THIRD-PARTY-NOTICES.md; do
        cp "$here/../../$f" "$w/assets/licences/" || { echo "$f has to go with the app" >&2; exit 1; }
    done
fi
"$bt/aapt2" compile --dir "$resources/res" -o "$w/res.zip"
# GIVEN_OUT=1: a test build that behaves as one that is given out: no debugging, no pictures of its screens, nothing left by a crash.
set -- --debug-mode
[ -z "${GIVEN_OUT:-}" ] || set --
if [ "$sideload" = yes ]; then
    # Distinguish the preview in the launcher, share sheet and credential picker.
    python3 - "$resources/AndroidManifest.xml" "$name" <<'PYTHON'
from pathlib import Path
import sys
import xml.etree.ElementTree as ET
path = Path(sys.argv[1])
doc = ET.parse(path)
android = 'http://schemas.android.com/apk/res/android'
ET.register_namespace('android', android)
label = '{' + android + '}label'
for node in doc.iter():
    if node.get(label) in ('Vulti', 'Vulti Blood'):
        node.set(label, sys.argv[2])
doc.write(path, encoding='utf-8')
PYTHON
    set -- --replace-version --version-code "$build" --version-name "$version"
fi
[ "$bundle" = no ] || set -- --proto-format "$@"
"$bt/aapt2" link "$@" ${APP_ID:+--rename-manifest-package $APP_ID --rename-resources-package $APP_ID} -o "$w/a.apk" -I "$pf/android.jar" --manifest "$resources/AndroidManifest.xml" "$w/res.zip"
if [ -d "$w/assets" ]; then (cd "$w" && zip -q -r a.apk assets); fi
if [ "$bundle" = yes ]; then
    mkdir -p "$w/base/manifest" "$w/base/dex" "$w/base/lib"
    (cd "$w/base" && unzip -q ../a.apk && mv AndroidManifest.xml manifest/ && cp ../classes.dex dex/ && cp -R "../lib/$abi" lib/ && zip -q -r -X ../base.zip .)
    # The pages of 16 KiB hold for the APKs that Play makes from it as well.
    echo '{"optimizations":{"uncompressNativeLibraries":{"enabled":true,"alignment":"PAGE_ALIGNMENT_16K"}}}' > "$w/config.json"
    java -jar "$BUNDLETOOL" build-bundle --modules="$w/base.zip" --config="$w/config.json" --output="$w/b.aab"
    java -jar "$BUNDLETOOL" validate --bundle="$w/b.aab" > "$w/valid"
    java -jar "$BUNDLETOOL" dump manifest --bundle="$w/b.aab" > "$w/manifest.xml"
    grep -Fq "package=\"$APP_ID\"" "$w/manifest.xml" && grep -Fq "android:versionCode=\"$build\"" "$w/manifest.xml" && grep -Fq "android:versionName=\"$version\"" "$w/manifest.xml"
    if grep -q 'android:debuggable="true"' "$w/manifest.xml"; then echo "debuggable package" >&2; exit 1; fi
    jarsigner -keystore "$VULTI_KEYSTORE" -storepass:file "$VULTI_STORE_PASS_FILE" -keypass:file "${VULTI_KEY_PASS_FILE:-$VULTI_STORE_PASS_FILE}" \
        -sigalg SHA256withRSA -digestalg SHA-256 "$w/b.aab" "$VULTI_ALIAS" > "$w/signed" || { cat "$w/signed" >&2; exit 1; }
    # jarsigner -verify ends in 0 for a file that nobody signed too.
    jarsigner -verify "$w/b.aab" | grep -qx 'jar verified.'
    mv "$w/b.aab" "$out"; ls -l "$out"; exit 0
fi
(cd "$w" && zip -q a.apk classes.dex && zip -q -0 a.apk lib/$abi/libapp.so)
"$bt/zipalign" -f -P 16 4 "$w/a.apk" "$w/b.apk"
if [ "$sideload" = yes ]; then
    # apksigner tries the store password first by default. Asking for
    # two passwords from one stream would consume two lines.
    set --
    if [ -n "${VULTI_KEY_PASS_FILE:-}" ] && [ "$VULTI_KEY_PASS_FILE" != "$VULTI_STORE_PASS_FILE" ]; then
        set -- --key-pass "file:$VULTI_KEY_PASS_FILE"
    fi
    "$bt/apksigner" sign --ks "$VULTI_KEYSTORE" --ks-key-alias "$VULTI_ALIAS" \
        --ks-pass "file:$VULTI_STORE_PASS_FILE" "$@" \
        --out "$w/signed.apk" "$w/b.apk"
    "$bt/zipalign" -c -P 16 4 "$w/signed.apk"
    "$bt/apksigner" verify --verbose --print-certs "$w/signed.apk"
    "$bt/aapt2" dump badging "$w/signed.apk" > "$w/badging"
    grep -F "package: name='$APP_ID' versionCode='$build' versionName='$version'" "$w/badging"
    if grep -q 'application-debuggable' "$w/badging"; then echo "debuggable package" >&2; exit 1; fi
    mv "$w/signed.apk" "$out"
else
    [ -f "$w.jks" ] || keytool -genkeypair -keystore "$w.jks" -storepass testing -alias k -keyalg EC -dname CN=test -validity 3650
    "$bt/apksigner" sign --ks "$w.jks" --ks-pass pass:testing --out "$out" "$w/b.apk"
fi
ls -l "$out"
