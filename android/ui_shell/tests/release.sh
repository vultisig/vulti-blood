#!/bin/sh
# release.sh [scratch-parent]      the build switch of apk.sh (release/lib.sh), with a stand-in library and two tiny tables of words: no app is made.
# A release build refuses a missing or a lab's id and name, every test override and every key; what it makes is unsigned, cannot be debugged, has
# release/version's version and the id and name asked for, and is the same bytes from another folder. A test build beside it is what the check finds.
# Needs ANDROID_HOME (platform 36, build tools 36), ANDROID_NDK_HOME, BLOOD_SRC with the Android toolkit, VB_BUNDLETOOL (bundletool's jar), a JDK.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd); root=$here/../..
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/android-release.XXXXXXXX"); trap 'rm -rf "$d"' EXIT
: "${VB_BUNDLETOOL:?the jar of bundletool}"
unset VULTI_ANDROID_ID VULTI_APP_NAME APP_ID TEST_KEYS TEST_BROWSER EMULATOR UI_TREE ABI VULTI_KEYSTORE VULTI_ALIAS VULTI_STORE_PASS_FILE VULTI_KEY_PASS_FILE WORDS
llvm=$(ls -d "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*)
printf '#include <jni.h>\nJNIEXPORT jint JNICALL JNI_OnLoad(JavaVM *vm, void *r) { (void)vm; (void)r; return JNI_VERSION_1_6; }\n' > "$d/stand-in.c"
"$llvm/bin/clang" --target=aarch64-linux-android31 -fPIC -shared -nostdlib -Wl,-z,max-page-size=16384 "$d/stand-in.c" -o "$d/libapp.so"
"$llvm/bin/clang" --target=x86_64-linux-android31 -fPIC -shared -nostdlib -Wl,-z,max-page-size=16384 "$d/stand-in.c" -o "$d/libx64.so"
mkdir "$d/words"; echo '{"Sample":"Sample"}' > "$d/words/en.json"; echo '{"Sample":"Beispiel"}' > "$d/words/de.json"
WORDS=$d/words; export WORDS
release() { VB_KIND=release sh "$here/apk.sh" "$@" > "$d/log" 2>&1; }
refused() { # WHAT WORDS-OF-THE-MESSAGE COMMAND...
    what=$1 said=$2; shift 2
    if "$@"; then echo "release.sh: not refused: $what" >&2; exit 1; fi
    grep -q "$said" "$d/log" || { echo "release.sh: $what was refused with other words:" >&2; cat "$d/log" >&2; exit 1; }
    refusals=$((refusals + 1))
}
refusals=0; id=org.example.rehearsal name='A Rehearsal'
try() { env LOG="$d/log" VB_KIND=release "$@" sh -c 'sh "$0" "$@" > "$LOG" 2>&1' "$here/apk.sh" "$d/libapp.so" "$d/x.apk" "$d/x.aab"; }
refused "no id" 'VULTI_ANDROID_ID is not set' try VULTI_APP_NAME="$name"
refused "no name" 'VULTI_APP_NAME is not set' try VULTI_ANDROID_ID=$id
refused "the test builds' id" "test builds' id" try VULTI_ANDROID_ID=com.vulti.blood VULTI_APP_NAME="$name"
refused "the preview's id" "lab's name" try VULTI_ANDROID_ID=com.vulti.blood.preview VULTI_APP_NAME="$name"
refused "the released app's id" "released app's" try VULTI_ANDROID_ID=org.vulti.app VULTI_APP_NAME="$name"
refused "the released app's name" "released app's" try VULTI_ANDROID_ID=$id VULTI_APP_NAME=Vulti
refused "an id that is none" 'not an application id' try VULTI_ANDROID_ID='org.example.a b' VULTI_APP_NAME="$name"
for v in TEST_KEYS TEST_BROWSER EMULATOR APP_ID UI_TREE VULTI_KEYSTORE VULTI_ALIAS VULTI_STORE_PASS_FILE VULTI_KEY_PASS_FILE; do
    refused "$v" "$v is set" try VULTI_ANDROID_ID=$id VULTI_APP_NAME="$name" $v=1
done
refused "another ABI" 'arm64-v8a' try VULTI_ANDROID_ID=$id VULTI_APP_NAME="$name" ABI=x86_64
refused "no words" 'WORDS' try VULTI_ANDROID_ID=$id VULTI_APP_NAME="$name" WORDS=
refused "no bundle" 'makes both' env LOG="$d/log" VB_KIND=release VULTI_ANDROID_ID=$id VULTI_APP_NAME="$name" sh -c 'sh "$0" "$@" > "$LOG" 2>&1' "$here/apk.sh" "$d/libapp.so" "$d/x.apk"
refused "the preview" 'not signed here' env LOG="$d/log" VB_KIND=release sh -c 'sh "$0" "$@" > "$LOG" 2>&1' "$here/apk.sh" --sideload 1.0 1 "$d/libapp.so" "$d/x.apk"
if env LOG="$d/log" VB_KIND=release VULTI_ANDROID_ID=$id VULTI_APP_NAME="$name" sh -c 'sh "$0" "$@" > "$LOG" 2>&1' "$here/apk.sh" "$d/libx64.so" "$d/x.apk" "$d/x.aab"; then echo "release.sh: a library for another processor was packed" >&2; exit 1; fi; refusals=$((refusals + 1))
[ ! -e "$d/x.apk" ] && [ ! -e "$d/x.aab" ] || { echo "release.sh: a refused build left a package" >&2; exit 1; }
# The bundle's second half: that processor's library and no other, and the APK has nothing of it.
four() { env LOG="$d/log" VB_KIND=release VULTI_ANDROID_ID=$id VULTI_APP_NAME="$name" "$@"; }
refused "an arm64 library as the x86-64 half" 'not for x86-64' four sh -c 'sh "$0" "$@" > "$LOG" 2>&1' "$here/apk.sh" "$d/libapp.so" "$d/x.apk" "$d/x.aab" "$d/libapp.so"
refused "a second half in a test build" 'usage' four VB_KIND=test sh -c 'sh "$0" "$@" > "$LOG" 2>&1' "$here/apk.sh" "$d/libapp.so" "$d/x.apk" "$d/x.aab" "$d/libx64.so"
four sh "$here/apk.sh" "$d/libapp.so" "$d/both/a.apk" "$d/both/a.aab" "$d/libx64.so" > "$d/log" 2>&1 || { cat "$d/log" >&2; exit 1; }
[ "$(unzip -Z1 "$d/both/a.aab" | grep '/lib/' | tr '\n' ' ')" = "base/lib/arm64-v8a/libapp.so base/lib/x86_64/libapp.so " ] && [ "$(unzip -Z1 "$d/both/a.apk" | grep '^lib/')" = lib/arm64-v8a/libapp.so ] || { echo "release.sh: the two halves are not where they belong" >&2; exit 1; }
# Twice, from two folders.
export VULTI_ANDROID_ID=$id VULTI_APP_NAME="$name"
release "$d/libapp.so" "$d/one/a.apk" "$d/one/a.aab" || { cat "$d/log" >&2; exit 1; }
mkdir -p "$d/another/folder"; cp "$d/libapp.so" "$d/another/"
release "$d/another/libapp.so" "$d/another/folder/a.apk" "$d/another/folder/a.aab" || { cat "$d/log" >&2; exit 1; }
cmp "$d/one/a.apk" "$d/another/folder/a.apk"; cmp "$d/one/a.aab" "$d/another/folder/a.aab"; cmp "$d/one/a.apk" "$d/both/a.apk"
bt=$(ls -d "$ANDROID_HOME"/build-tools/* | tail -n 1)
if "$bt/apksigner" verify "$d/one/a.apk" > /dev/null 2>&1; then echo "release.sh: the release APK is signed" >&2; exit 1; fi
"$bt/zipalign" -c -P 16 4 "$d/one/a.apk"
if grep -a -q -F "$d" "$d/one/a.apk" "$d/one/a.aab"; then echo "release.sh: a package names the folder it was built in" >&2; exit 1; fi
vb_root=$root; . "$root/release/lib.sh"
"$bt/aapt2" dump badging "$d/one/a.apk" > "$d/badging"
grep -q "^package: name='$id' versionCode='$VB_BUILD' versionName='$VB_VERSION' " "$d/badging" && grep -qxF "application-label:'$name'" "$d/badging"
if grep -q application-debuggable "$d/badging"; then echo "release.sh: the release APK can be debugged" >&2; exit 1; fi
java -jar "$VB_BUNDLETOOL" build-apks --bundle="$d/one/a.aab" --output="$d/u.apks" --mode=universal --aapt2="$bt/aapt2" > "$d/log" 2>&1 || { cat "$d/log" >&2; exit 1; }
unzip -q "$d/u.apks" universal.apk -d "$d"; unzip -Z1 "$d/universal.apk" | grep -qxF lib/arm64-v8a/libapp.so
ANDROID_HOME=$ANDROID_HOME python3 "$root/release/check.py" android "$d/one/a.apk" "$d/one/a.aab" > "$d/check" 2>&1 || { cat "$d/check" >&2; exit 1; }
# A build that takes the released app's place (decision 74) carries the component names that Android keeps a person's choices by: AutoFill and passkeys on
# or off, and the icon on the home screen. Each is in the code, and the app's own are not declared beside them. Any other build has none of them.
takes() { "$bt/aapt2" dump xmltree --file AndroidManifest.xml "$1" | sed -n 's/^ *A: [^ ]*:name(0x01010003)="\([^"]*\)".*/\1/p'; }
held="com.vulti.blood.released com.vulti.app.VultiAutofillService com.vulti.app.VultiCredentialService com.vulti.app.MainActivity"
for c in $held; do if takes "$d/one/a.apk" | grep -qxF "$c"; then echo "release.sh: $c is in a build that replaces nothing" >&2; exit 1; fi; done
over="VULTI_BUNDLE_ID=org.vulti.app VULTI_HOST_NAME=com.vulti.host VULTI_TEAM=5BP27CHH4Y VULTI_CHROME_ID=- VULTI_EDGE_ID=- VULTI_ANDROID_ID=org.vulti.app VULTI_APP_NAME=Vulti REPLACES_RELEASED=yes"
# A release under that app's own id and name alone; without the word REPLACES_RELEASED=yes both were refused above. A test build only where the rehearsal is asked for.
refused "the released names without the switch" "released app's" try $over REPLACES_RELEASED=
refused "another id in the released app's place" "are not the released app's" try $over VULTI_ANDROID_ID=$id
refused "another name in the released app's place" "are not the released app's" try $over VULTI_APP_NAME="$name"
refused "a test build in the released app's place" 'in a rehearsal alone' try $over VB_KIND=test
refused "the preview in the released app's place" 'in a rehearsal alone' env LOG="$d/log" REPLACES_RELEASED=yes VULTI_KEYSTORE=/dev/null VULTI_ALIAS=x VULTI_STORE_PASS_FILE=/dev/null sh -c 'sh "$0" "$@" > "$LOG" 2>&1' "$here/apk.sh" --sideload 1.0 1 "$d/libapp.so" "$d/x.apk"
env $over VB_KIND=release sh "$here/apk.sh" "$d/libapp.so" "$d/place/a.apk" "$d/place/a.aab" > "$d/log" 2>&1 || { cat "$d/log" >&2; exit 1; }
if "$bt/apksigner" verify "$d/place/a.apk" > /dev/null 2>&1; then echo "release.sh: the release APK in the released app's place is signed" >&2; exit 1; fi
"$bt/aapt2" dump badging "$d/place/a.apk" > "$d/badging"
grep -q "^package: name='org.vulti.app' versionCode='$VB_BUILD' versionName='$VB_VERSION' " "$d/badging" && grep -qxF "application-label:'Vulti'" "$d/badging"
if grep -q application-debuggable "$d/badging"; then echo "release.sh: the release APK in the released app's place can be debugged" >&2; exit 1; fi
env $over ANDROID_HOME=$ANDROID_HOME python3 "$root/release/check.py" android "$d/place/a.apk" "$d/place/a.aab" > "$d/check" 2>&1 || { cat "$d/check" >&2; exit 1; }
env $over VB_KIND=test REHEARSE_UPDATE=1 sh "$here/apk.sh" "$d/libapp.so" "$d/over/a.apk" > "$d/log" 2>&1 || { cat "$d/log" >&2; exit 1; }
takes "$d/over/a.apk" > "$d/names"; takes "$d/place/a.apk" | cmp - "$d/names"
for c in $held; do grep -qxF "$c" "$d/names" || { echo "release.sh: an update would forget the choice kept by $c" >&2; exit 1; }; done
for c in Fill Passkeys; do if grep -qxF "com.vulti.blood.$c" "$d/names"; then echo "release.sh: two of $c are declared" >&2; exit 1; fi; done
[ "$(grep -c LAUNCHER "$d/names")" = "$(takes "$d/one/a.apk" | grep -c LAUNCHER)" ]
# aapt2 does not complete the name that an alias points at, and Android refuses a package whose alias points at nothing.
to=$("$bt/aapt2" dump xmltree --file AndroidManifest.xml "$d/over/a.apk" | sed -n 's/^ *A: [^ ]*:targetActivity([^)]*)="\([^"]*\)".*/\1/p')
grep -qxF "$to" "$d/names" || { echo "release.sh: the icon points at ${to:-nothing}, which is no activity here" >&2; exit 1; }
unzip -p "$d/over/a.apk" classes.dex > "$d/dex"
for c in VultiAutofillService VultiCredentialService; do grep -a -q -F "Lcom/vulti/app/$c;" "$d/dex" || { echo "release.sh: $c is declared and not there" >&2; exit 1; }; done
# A test build beside it: signed with the key made here, to be debugged, under the lab's id; the check says so.
unset VULTI_ANDROID_ID VULTI_APP_NAME
sh "$here/apk.sh" "$d/libapp.so" "$d/test/a.apk" "$d/test/a.aab" > "$d/log" 2>&1 || { cat "$d/log" >&2; exit 1; }
"$bt/apksigner" verify "$d/test/a.apk" > /dev/null 2>&1
"$bt/aapt2" dump badging "$d/test/a.apk" | grep -q "^package: name='com.vulti.blood' versionCode='$VB_BUILD' versionName='$VB_VERSION' "
"$bt/aapt2" dump badging "$d/test/a.apk" | grep -q application-debuggable
if python3 "$root/release/check.py" android "$d/test/a.apk" "$d/test/a.aab" > "$d/check" 2>&1; then echo "release.sh: the check passed a test build" >&2; exit 1; fi
grep -q "can be debugged" "$d/check" && grep -q "is a test build's" "$d/check" && grep -q "CN=test" "$d/check"
echo "release switch of apk.sh: $refusals refusals; unsigned APK and bundle, the same bytes from two folders; a test build beside them is found by the check"
