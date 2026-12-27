#!/bin/sh
# app.sh RELEASED.apk OUT.apk ABI=LIBRARY.so ...    the released watch app with other libraries in it, signed with a key made here for tests.
# RELEASED: watch-release-unsigned.apk, built from vultisig/vulti 3f6bfc16 by its own Gradle files. Nothing else in it is touched: the program,
# the words and the resources stay byte for byte. An ABI that is not named loses its library, so that no watch takes the Rust by mistake.
# EXPERIMENT. Nothing ships.
set -eu
src=$(cd "$(dirname "$1")" && pwd)/$(basename "$1"); mkdir -p "$(dirname "$2")"; out=$(cd "$(dirname "$2")" && pwd)/$(basename "$2"); shift 2
w=$out.build; rm -rf "${w:?}"; mkdir -p "$w"; cp "$src" "$w/a.apk"; bt=$(ls -d "$ANDROID_HOME"/build-tools/* | tail -1)
have=" "
for x in "$@"; do mkdir -p "$w/lib/${x%%=*}"; cp "${x#*=}" "$w/lib/${x%%=*}/libvulti_ffi.so"; have="$have${x%%=*} "; done
for abi in arm64-v8a armeabi-v7a; do case $have in *" $abi "*) ;; *) (cd "$w" && zip -q -d a.apk "lib/$abi/*") ;; esac; done
(cd "$w" && zip -q -0 -r a.apk lib)
"$bt/zipalign" -P 16 4 "$w/a.apk" "$w/b.apk"
key=${KEY:-$w/key.jks}; [ -f "$key" ] || keytool -genkeypair -keystore "$key" -storepass android -keypass android -alias a -keyalg RSA -keysize 2048 -validity 100 -dname CN=test > /dev/null 2>&1
"$bt/apksigner" sign --ks "$key" --ks-pass pass:android --out "$out" "$w/b.apk"
rm -f "$w"/*.apk; echo "app: $(wc -c < "$out") bytes"
