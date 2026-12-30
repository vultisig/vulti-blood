#!/bin/sh
# What `apk.sh --release` gives out, with a key made here and a stand-in library: id, name, versions, no debugging, the rules for backups, the notices,
# 16 KiB pages; and what it has to refuse. Needs ANDROID_HOME, ANDROID_NDK_HOME, BLOOD_SRC, WORDS, BUNDLETOOL.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
: "${WORDS:?}" "${BUNDLETOOL:?}"
tmp=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/release.XXXXXXXX"); trap 'rm -rf "$tmp"' EXIT
# In a copy of the tree, so that notices can be there or not.
mkdir -p "$tmp/r/android"; cp -R "$here/.." "$tmp/r/android/ui_shell"; cp "$here/../../../LICENSE" "$here/../../../NOTICE" "$tmp/r/"; ln -s "$(realpath "$here/../../../blood")" "$tmp/r/blood"
apk=$tmp/r/android/ui_shell/apk.sh
cc=$(ls "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin/aarch64-linux-android31-clang)
echo 'int JNI_OnLoad(void *v, void *r) { return 0x10006; }' > "$tmp/a.c"
"$cc" -shared -Wl,-z,max-page-size=16384 -o "$tmp/a.so" "$tmp/a.c"; "$cc" -shared -Wl,-z,max-page-size=4096 -o "$tmp/small.so" "$tmp/a.c"
echo testing > "$tmp/pass"
export VULTI_KEYSTORE=$tmp/k.jks VULTI_ALIAS=k VULTI_STORE_PASS_FILE=$tmp/pass
keytool -genkeypair -keystore "$VULTI_KEYSTORE" -storepass testing -alias k -keyalg RSA -keysize 2048 -dname CN=test -validity 30 2>/dev/null
bt=$(ls -d "$ANDROID_HOME"/build-tools/* | tail -n 1) n=0
no() { what=$1 why=$2; shift 2; if "$@" > "$tmp/log" 2>&1; then echo "not refused: $what" >&2; exit 1; fi
    grep -q -- "$why" "$tmp/log" || { echo "refused for another reason: $what" >&2; cat "$tmp/log" >&2; exit 1; }; n=$((n + 1)); }
no "without the notices" "THIRD-PARTY-NOTICES.md has to go" "$apk" --release 1.2 34 "$tmp/a.so" "$tmp/o.apk"
echo test > "$tmp/r/THIRD-PARTY-NOTICES.md"
no "4 KiB pages" "16 KiB pages" "$apk" --release 1.2 34 "$tmp/small.so" "$tmp/o.apk"
no "no build number" "invalid build" "$apk" --release 1.2 0 "$tmp/a.so" "$tmp/o.apk"
no "open keys" "without test overrides" env TEST_KEYS=1 "$apk" --release 1.2 34 "$tmp/a.so" "$tmp/o.apk"
no "a bad id" "invalid VULTI_ANDROID_ID" env VULTI_ANDROID_ID='a b' "$apk" --release 1.2 34 "$tmp/a.so" "$tmp/o.apk"
no "a preview as a bundle" "a preview is an APK" "$apk" --sideload 1.2 34 "$tmp/a.so" "$tmp/o.aab"
no "a wrong password" "password was incorrect" env VULTI_STORE_PASS_FILE="$tmp/a.c" "$apk" --release 1.2 34 "$tmp/a.so" "$tmp/o.aab"
[ ! -e "$tmp/o.apk" ] && [ ! -e "$tmp/o.aab" ]
looks() {
    f=$1 id=$2
    "$bt/aapt2" dump badging "$f" > "$tmp/b"
    grep -Fq "package: name='$id' versionCode='34' versionName='1.2'" "$tmp/b"
    grep -Fq "application-label:'Vulti Blood'" "$tmp/b"
    if grep -q debuggable "$tmp/b"; then echo "can be debugged" >&2; exit 1; fi
    "$bt/aapt2" dump xmltree --file AndroidManifest.xml "$f" > "$tmp/x"
    for a in dataExtractionRules 'supportsRtl(.*)=true' 'allowBackup(.*)=false'; do grep -q "$a" "$tmp/x" || { echo "missing: $a" >&2; exit 1; }; done
    # Two apps side by side: no label is the released app's alone, and its links are not asked for.
    if grep -E 'label\([^)]*\)="Vulti"|otpauth|autoVerify' "$tmp/x"; then exit 1; fi
    for a in LICENSE NOTICE THIRD-PARTY-NOTICES.md; do unzip -l "$f" | grep -q "assets/licences/$a"; done
    "$bt/zipalign" -c -P 16 4 "$f"
}
"$apk" --release 1.2 34 "$tmp/a.so" "$tmp/o.apk" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
looks "$tmp/o.apk" org.vulti.blood
VULTI_ANDROID_ID=org.example.other "$apk" --release 1.2 34 "$tmp/a.so" "$tmp/o.aab" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
java -jar "$BUNDLETOOL" build-apks --mode=universal --bundle="$tmp/o.aab" --output="$tmp/o.apks" --ks="$VULTI_KEYSTORE" --ks-pass=pass:testing --ks-key-alias=k > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
(cd "$tmp" && unzip -q o.apks universal.apk); looks "$tmp/universal.apk" org.example.other
echo "release: $n refused, an APK and a bundle as they should be"
