#!/bin/sh
# release/android.sh OUT      the Android app as Play takes it (.aab) and as a phone installs it (.apk), for arm64-v8a, both UNSIGNED. Called by release/build.sh.
# VB_ANDROID_X64=yes: the .aab has an x86_64 half too, as the released app's has, for Chromebooks; the .apk never. The security session has
# read it and said yes for the store's bundle on one condition, which this script holds: the app says "This can take a few minutes" while it hides the key in a picture (minutes on a slow machine).
# Needs: the pinned blood on the path with BLOOD_SRC and BLOOD_STD_STORE (release/README.md), a JDK of release/pins' version, python3, unzip.
# The SDK platform, build tools, NDK and bundletool are release/pins', fetched and checked by release/tools.sh: the environment's ANDROID_HOME is not used.
# From the environment, with no default: VULTI_ANDROID_ID, the application id, and VULTI_APP_NAME. The app's names inside the program (release/names.py)
# are the same two unless VULTI_BUNDLE_ID says otherwise; the browsers' host is a desktop's and has no part on a phone.
# The owner signs what this makes: reports/production/android.md.
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$here/..; VB_PACKAGED=yes; export VB_PACKAGED; . "$here/lib.sh"; . "$here/tools.sh"
mkdir -p "${1:?the folder for the packages}"; out=$(cd "$1" && pwd)
id=$(vb_id VULTI_ANDROID_ID "" "the application id") || exit 64; name=$(vb_id VULTI_APP_NAME "" "the name people see") || exit 64
VULTI_BUNDLE_ID=${VULTI_BUNDLE_ID:-$id} VULTI_HOST_NAME=${VULTI_HOST_NAME:-$id.host}; export VULTI_BUNDLE_ID VULTI_HOST_NAME
case $(javac -version 2>&1 | tail -n 1) in "javac $VB_PIN_JDK."*) ;; *) vb_die "javac is not JDK $VB_PIN_JDK (release/pins): $(javac -version 2>&1 | tail -n 1)" ;; esac
vb_android
# The C compiler here is the NDK's own clang and no other (release/pins): build.sh's vb_llvm named clang-18 for the other platforms.
unset BLOOD_CC
grep -q "^Pkg.Revision = $VB_PIN_ANDROID_NDK_VERSION\$" "$ANDROID_NDK_HOME/source.properties" || vb_die "$ANDROID_NDK_HOME is not NDK $VB_PIN_ANDROID_NDK_VERSION (release/pins)"
[ "$(sha256sum < "$ANDROID_NDK_HOME/$VB_PIN_ANDROID_NDK_CLANG" | cut -c1-64)" = "$VB_PIN_ANDROID_NDK_CLANG_SHA256" ] || vb_die "the NDK's clang is not the pinned one's bytes (release/pins: ANDROID_NDK_CLANG)"
[ "$(readlink -f "$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/clang")" = "$(readlink -f "$ANDROID_NDK_HOME/$VB_PIN_ANDROID_NDK_CLANG")" ] || vb_die "the NDK's clang does not lead to $VB_PIN_ANDROID_NDK_CLANG"
N=$ANDROID_NDK_HOME
vb_held "$N/$VB_PIN_ANDROID_NDK_LLD" "$VB_PIN_ANDROID_NDK_LLD_SHA256" ANDROID_NDK_LLD
vb_held "$N/$VB_PIN_ANDROID_NDK_STRIP" "$VB_PIN_ANDROID_NDK_STRIP_SHA256" ANDROID_NDK_STRIP
[ "$(readlink -f "$N/toolchains/llvm/prebuilt/linux-x86_64/bin/ld.lld")" = "$(readlink -f "$N/$VB_PIN_ANDROID_NDK_LLD")" ] || vb_die "the NDK's ld.lld does not lead to $VB_PIN_ANDROID_NDK_LLD"
w=$out/work; rm -rf "$w"; mkdir -p "$w"
vb_made_by "$w" cc "$N/$VB_PIN_ANDROID_NDK_CLANG"; vb_made_by "$w" ld "$N/$VB_PIN_ANDROID_NDK_LLD"; vb_made_by "$w" strip "$N/$VB_PIN_ANDROID_NDK_STRIP"
{ javac -version 2>&1 | tail -n 1; blood --version; echo "ANDROID_HOME=$ANDROID_HOME ANDROID_NDK_HOME=$ANDROID_NDK_HOME VB_BUNDLETOOL=$VB_BUNDLETOOL"; echo "c compiler: the NDK's $VB_PIN_ANDROID_NDK_CLANG $VB_PIN_ANDROID_NDK_CLANG_SHA256; BLOOD_CC unset"; } > "$w/tools.txt"
# The words: the translators' tables of the released app, at the pinned commit.
words=$(vb_repo VULTI "$VB_PIN_VULTI_SRC")
mkdir -p "$w/words"; git -C "$words" archive "$VB_PIN_VULTI_SRC" i18n/words | tar -xf - -C "$w/words"
python3 -B "$vb_root/blood/ui_app/words.py" --tables "$w/words/i18n/words" > "$w/words.log" || { cat "$w/words.log" >&2; exit 1; }   # a text with no translation stops the build
# The phone's workspace, with in_release's files over the test doors (the build switch), and its one library.
unset UI_TREE EMULATOR TEST_KEYS TEST_BROWSER APP_ID ABI     # UI_REV is build.sh's: the pinned toolkit (lib.sh vb_toolkit)
sh "$vb_root/android/ui_shell/workspace.sh" "$w/ws" > "$w/workspace.log" 2>&1 || { tail -20 "$w/workspace.log" >&2; exit 1; }
# The same link with its functions' names in it, in work/names, for nobody else (release/named-cc).
sh "$here/named-ndk.sh" "$N" "$w/ndk"
half() {     # TARGET NAME [--x86-64]: the library for TARGET as ws/NAME/libapp.so, and its link with names as names/NAME/libapp.so.named
    mkdir -p "$w/ws/$2"
    (cd "$w/ws" && VB_NAMES=$w/names ANDROID_NDK_HOME=$w/ndk blood build app --emit cdylib --target "$1" ${VB_PACKAGED:+--strip-blame} -o "$2/libapp.so") > "$w/blood-$2.log" 2>&1 || { tail -30 "$w/blood-$2.log" >&2; exit 1; }
    n=$w/names/$(sha256sum < "$w/ws/$2/libapp.so" | cut -c1-16).named; [ -f "$n" ] || vb_die "no link with names of $2/libapp.so"; python3 "$vb_root/checks/crash/where.py" "$n" "$w/ws/$2/libapp.so"; mkdir "$w/names/$2"; mv "$n" "$w/names/$2/libapp.so.named"; rm -f "$w"/names/*.named
    python3 "$vb_root/android/ui_shell/tests/native-library.py" "$w/ws/$2/libapp.so" ${3:-} > "$w/native-$2.log" 2>&1 || { cat "$w/native-$2.log" >&2; exit 1; }
}
half android-arm64 arm64-v8a; x64= halves=1
case ${VB_ANDROID_X64:-} in yes) grep -rqF 'This can take a few minutes' "$vb_root/blood/ui_app/screens" || vb_die "VB_ANDROID_X64=yes, and the app does not say 'This can take a few minutes' while it hides the key in a picture"
    half android-x64 x86_64 --x86-64; x64=$w/ws/x86_64/libapp.so halves=2 ;; '') ;; *) vb_die "VB_ANDROID_X64 is $VB_ANDROID_X64: yes, or nothing" ;; esac
slug=$(printf %s "$name" | tr 'A-Z' 'a-z' | sed 's/[^a-z0-9]\{1,\}/-/g; s/^-//; s/-$//'); base=$slug-android-$VB_VERSION-arm64-v8a-unsigned bundle=$slug-android-$VB_VERSION-arm64-v8a${x64:+-x86_64}-unsigned
WORDS=$w/words/i18n/words sh "$vb_root/android/ui_shell/apk.sh" "$w/ws/arm64-v8a/libapp.so" "$w/pkg/$base.apk" "$w/pkg/$bundle.aab" ${x64:+"$x64"} > "$w/apk.log" 2>&1 || { tail -20 "$w/apk.log" >&2; exit 1; }
# What Play will make of the bundle: bundletool must be able to cut an APK from it.
java -jar "$VB_BUNDLETOOL" build-apks --bundle="$w/pkg/$bundle.aab" --output="$w/universal.apks" --mode=universal --aapt2="$ANDROID_HOME/build-tools/$VB_PIN_ANDROID_BUILD_TOOLS/aapt2" > "$w/build-apks.log" 2>&1 || { cat "$w/build-apks.log" >&2; exit 1; }
unzip -q -o "$w/universal.apks" universal.apk -d "$w" && [ "$(unzip -Z1 "$w/universal.apk" | grep -cxE 'lib/(arm64-v8a|x86_64)/libapp[.]so')" = $halves ] || vb_die "bundletool made no APK with the libraries from the bundle"
cp "$w/pkg/$base.apk" "$w/pkg/$bundle.aab" "$out/"
