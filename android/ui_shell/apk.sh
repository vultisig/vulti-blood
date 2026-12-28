#!/bin/sh
# apk.sh LIBAPP.so OUT.apk      the library, the toolkit's View and Main.java as an app to install, signed with a key made here. A TEST BUILD: its screens can be
# pictured and it can be debugged. Without Gradle: javac, d8 and aapt2 of the SDK. Needs ANDROID_HOME, ANDROID_NDK_HOME, BLOOD_SRC, and WORDS,
# the app's i18n/words, for more than English.
set -eu
here=$(cd "$(dirname "$0")" && pwd); so=$(realpath "$1"); mkdir -p "$(dirname "$2")"; out=$(realpath "$(dirname "$2")")/$(basename "$2")
. "$here/toolkit.sh"
bt=$(ls -d "$ANDROID_HOME"/build-tools/* | tail -n 1) pf=$(ls -d "$ANDROID_HOME"/platforms/android-3* | tail -n 1); w=$out.build abi=${ABI:-arm64-v8a}; rm -rf "$w"; mkdir -p "$w/c" "$w/lib/$abi"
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
"$bt/aapt2" compile --dir "$here/res" -o "$w/res.zip"
"$bt/aapt2" link --debug-mode ${APP_ID:+--rename-manifest-package $APP_ID --rename-resources-package $APP_ID} -o "$w/a.apk" -I "$pf/android.jar" --manifest "$here/AndroidManifest.xml" "$w/res.zip"
if [ -n "${WORDS:-}" ]; then mkdir -p "$w/assets/words"; python3 "$here/../../blood/i18n/pack.py" "$WORDS" "$w/assets/words.pack"; cp "$WORDS/en.json" "$w/assets/words/"; (cd "$w" && zip -q -r a.apk assets); fi
(cd "$w" && zip -q a.apk classes.dex && zip -q -0 a.apk lib/$abi/libapp.so)
"$bt/zipalign" -f -P 16 4 "$w/a.apk" "$w/b.apk"
[ -f "$w.jks" ] || keytool -genkeypair -keystore "$w.jks" -storepass testing -alias k -keyalg EC -dname CN=test -validity 3650
"$bt/apksigner" sign --ks "$w.jks" --ks-pass pass:testing --out "$out" "$w/b.apk"; ls -l "$out"
