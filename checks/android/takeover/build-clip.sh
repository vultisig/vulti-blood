#!/bin/bash
# build-clip.sh FOLDER KEYSTORE OUT.apk     the small app that fills the clipboard, for the test alone
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); ks=$(realpath "$2"); out=$(realpath -m "$3"); . "$1/env.sh"; w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
bt=$(ls -d "$ANDROID_HOME"/build-tools/*) jar=$(ls "$ANDROID_HOME"/platforms/*/android.jar); mkdir "$w/c"
javac -nowarn -source 17 -target 17 -cp "$jar" -d "$w/c" "$here/clip/Put.java" 2> "$w/log" || { cat "$w/log"; exit 1; }
"$bt/d8" --min-api 31 --lib "$jar" --output "$w" "$w"/c/test/clip/*.class; "$bt/aapt2" link -I "$jar" --manifest "$here/clip/AndroidManifest.xml" -o "$w/a.apk"; (cd "$w" && python3 -c 'import zipfile; zipfile.ZipFile("a.apk", "a").write("classes.dex")')
"$bt/zipalign" -f 4 "$w/a.apk" "$w/b.apk"; "$bt/apksigner" sign --ks "$ks" --ks-pass pass:test-only --out "$out" "$w/b.apk"; rm -f "$out.idsig"; echo "clip: $(wc -c < "$out") bytes"
