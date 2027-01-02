#!/bin/sh
# apk.sh LIBAPP.so OUT.apk [OUT.aab [X64.so]]     the library, the toolkit's View and Main.java as an app, without Gradle: javac, d8 and aapt2 of the SDK.
# X64.so, in a release build alone: the same library for x86-64, as the released app's bundle has it beside arm64. It goes into OUT.aab only, from which Play gives each
# device its own half; OUT.apk is a phone's.
# Needs ANDROID_HOME, ANDROID_NDK_HOME, BLOOD_SRC, and WORDS, the app's i18n/words, for more than English; for OUT.aab also VB_BUNDLETOOL, bundletool's jar.
# The version is release/version's. What it is depends on the build switch (release/lib.sh):
#   a TEST BUILD (the default): signed with a key made here; it can be debugged. Its id is the lab's, or APP_ID's or
#       VULTI_ANDROID_ID's to have two side by side. TEST_KEYS, TEST_BROWSER and EMULATOR are for it alone.
#   Whether the screens can be pictured is release/capture's, in either; the manifest says it.
#   VB_KIND=release: for people, and UNSIGNED: OUT.apk aligned and ready for apksigner, OUT.aab ready for jarsigner; signing is the owner's step
#       (reports/production/android.md) and no key is read or made here. Not debuggable; id and name from VULTI_ANDROID_ID and VULTI_APP_NAME with no
#       default; no test override is taken; the same commit and tools give the same bytes (sorted lists, the commit's time on every entry).
# apk.sh --sideload VERSION BUILD LIBAPP.so OUT.apk  Non-debuggable preview, with a persistent external signing identity. Not in a release build.
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$here/../..; . "$vb_root/release/lib.sh"
sideload=no
if [ "${1:-}" = --sideload ]; then
    vb_release && vb_die "--sideload is the preview's: a release build is not signed here"
    [ "$#" = 5 ] || { echo "usage: apk.sh --sideload VERSION BUILD LIBAPP.so OUT.apk" >&2; exit 2; }
    sideload=yes; version=$2; build=$3; shift 3
    case "$version" in ''|*[!0-9.]*|.*|*.|*..*) echo "invalid version" >&2; exit 2;; esac
    case "$build" in ''|*[!0-9]*|0*) echo "invalid build number" >&2; exit 2;; esac
    [ "$build" -le 2100000000 ] || exit 2
    [ -z "${TEST_KEYS:-}${TEST_BROWSER:-}${EMULATOR:-}${APP_ID:-}${GIVEN_OUT:-}" ] && [ "${ABI:-arm64-v8a}" = arm64-v8a ] ||
        { echo "sideload requires the normal arm64 device build without test overrides" >&2; exit 2; }
    : "${WORDS:?set WORDS}" "${VULTI_KEYSTORE:?set VULTI_KEYSTORE}" "${VULTI_ALIAS:?set VULTI_ALIAS}" "${VULTI_STORE_PASS_FILE:?set VULTI_STORE_PASS_FILE}"
    [ -r "$VULTI_KEYSTORE" ] && [ -r "$VULTI_STORE_PASS_FILE" ] || exit 2
    APP_ID=com.vulti.blood.preview; label='Vulti Blood Preview'
else
    version=$VB_VERSION build=$VB_BUILD
    if vb_release; then
        for v in TEST_KEYS TEST_BROWSER EMULATOR GIVEN_OUT APP_ID UI_TREE VULTI_KEYSTORE VULTI_ALIAS VULTI_STORE_PASS_FILE VULTI_KEY_PASS_FILE; do
            eval "[ -z \"\${$v:-}\" ]" || vb_die "$v is set: a release build takes no test override and no key"
        done
        [ "${ABI:-arm64-v8a}" = arm64-v8a ] || vb_die "ABI is $ABI: a release build is for arm64-v8a"
        [ "$#" = 3 ] || [ "$#" = 4 ] || vb_die "a release build makes both: apk.sh LIBAPP.so OUT.apk OUT.aab [X64.so]"
        : "${WORDS:?a release build has the translators words: WORDS}"
        [ "$build" -le 2100000000 ] || vb_die "BUILD is over Play's 2100000000"
    fi
    # The lab's id is the one the sources are written under; another is given to the package alone.
    APP_ID=$(vb_id VULTI_ANDROID_ID "${APP_ID:-com.vulti.blood}" "the application id") || exit 64
    case $APP_ID in *[!A-Za-z0-9_.]*|[!A-Za-z]*|*.|*..*|*.[0-9]*) vb_die "VULTI_ANDROID_ID=$APP_ID is not an application id" ;; *.*) ;; *) vb_die "VULTI_ANDROID_ID=$APP_ID has no dot" ;; esac
    if vb_release && [ "$APP_ID" = com.vulti.blood ]; then vb_die "VULTI_ANDROID_ID=com.vulti.blood is the test builds' id; a release build has its own"; fi
    [ "$APP_ID" != com.vulti.blood ] || APP_ID=
    label=$(vb_id VULTI_APP_NAME "" "the name people see") || exit 64
fi
[ "$#" = 2 ] || [ "$#" = 3 ] || { [ "$#" = 4 ] && [ "$sideload" = no ] && vb_release; } || { echo "usage: apk.sh LIBAPP.so OUT.apk [OUT.aab [X64.so, in a release build]]" >&2; exit 2; }
x64=; [ -z "${4:-}" ] || x64=$(realpath "$4")
so=$(realpath "$1"); mkdir -p "$(dirname "$2")"; out=$(realpath "$(dirname "$2")")/$(basename "$2"); aab=
if [ -n "${3:-}" ]; then mkdir -p "$(dirname "$3")"; aab=$(realpath "$(dirname "$3")")/$(basename "$3"); : "${VB_BUNDLETOOL:?the jar of bundletool, for the bundle}"; fi
# In the released app's place (decision 74, the owner's alone): its vaults are read and written there and back (runs 53279496961 and 53285372027, emulators and
# test vaults). A release build under that app's own id alone, or it would be an app beside it that looks for that one's store.
# REHEARSE_UPDATE=1, in a test build alone: to try the update with test vaults.
if vb_replaces && vb_release; then
    [ "$APP_ID" = org.vulti.app ] && [ "$label" = Vulti ] || vb_die "REPLACES_RELEASED=yes, and ${APP_ID:-no id}, $label are not the released app's org.vulti.app, Vulti"
elif vb_replaces && [ "${REHEARSE_UPDATE:-}" != 1 ]; then
    vb_die "REPLACES_RELEASED=yes: a test build takes the released app's place in a rehearsal alone: REHEARSE_UPDATE=1"
fi
. "$here/toolkit.sh"
bt=$(ls -d "$ANDROID_HOME"/build-tools/* | tail -n 1) pf=$(ls -d "$ANDROID_HOME"/platforms/android-3* | tail -n 1); w=$out.build abi=${ABI:-arm64-v8a}
SOURCE_DATE_EPOCH=$(vb_epoch); export SOURCE_DATE_EPOCH
if [ "$sideload" = yes ]; then w=$(mktemp -d); trap 'rm -rf "$w"' EXIT; else rm -rf "$w"; fi
if [ "$sideload" = yes ] || vb_release; then
    # Require the device ABI and 16 KiB-compatible native load segments.
    readelf=$(ls "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin/llvm-readelf)
    fits() { "$readelf" -h "$1" | grep -q "Machine:.*$2" && "$readelf" -lW "$1" | awk '/^ *LOAD / { n++; if ($NF != "0x4000" && $NF != "0x10000") exit 1 } END { if (!n) exit 1 }'; }
    fits "$so" AArch64 || vb_die "$so is not for arm64, or not on 16 KiB pages"
    [ -z "$x64" ] || fits "$x64" X86-64 || vb_die "$x64 is not for x86-64, or not on 16 KiB pages"
fi
mkdir -p "$w/c" "$w/stage/lib/$abi"
# Every list sorted by its bytes: the order the files lie in a folder is not the commit's.
src=$(find "$here/java" -name '*.java' | LC_ALL=C sort)
# TEST_KEYS=1: keys that lie open in a file, for a test vault that was made elsewhere.
[ -z "${TEST_KEYS:-}" ] || src="$(printf '%s\n' $src | grep -v /DeviceKeys.java) $here/emulator/keys/DeviceKeys.java"
# TEST_BROWSER=package:sha256: one more browser that AutoFill serves, in a test build alone, as the app's own debug build has it.
if [ -n "${TEST_BROWSER:-}" ]; then
    sed "s/Map.of(/new java.util.HashMap<>(Map.of(/; s/\(319b04\"))\);/\1) {{ put(\"${TEST_BROWSER%%:*}\", Set.of(\"${TEST_BROWSER##*:}\")); }};/" "$here/java/com/vulti/blood/Form.java" > "$w/Form.java"
    src="$(printf '%s\n' $src | grep -v /Form.java) $w/Form.java"
fi
# VB_LOOKS=1: the test build that looks for news while it is out of sight, to measure its battery (reports/net/phone-away.md).
if [ "${VB_LOOKS:-}" = 1 ]; then
    vb_release && vb_die "VB_LOOKS is for a measurement: a release build has it once it is decided"
    src="$(printf '%s\n' $src | grep -v /Looks.java) $here/looks/Looks.java"
fi
# Android keeps a person's choices by a component's name: who fills passwords, who keeps passkeys, where the icon lies. A build that takes the released app's
# place (decision 74) has those three under the released names, or the update would switch AutoFill off. The manifest below declares them.
if vb_replaces; then
    mkdir -p "$w/held/com/vulti/app"
    for c in VultiAutofillService:Fill VultiCredentialService:Passkeys; do
        printf 'package com.vulti.app;\npublic final class %s extends com.vulti.blood.%s {}\n' "${c%:*}" "${c#*:}" > "$w/held/com/vulti/app/${c%:*}.java"
        src="$src $w/held/com/vulti/app/${c%:*}.java"
    done
fi
stage_android_java "$w"
javac -nowarn -encoding UTF-8 -source 17 -target 17 -cp "$pf/android.jar" -d "$w/c" $src $(find "$w/$android_java" -name '*.java' | LC_ALL=C sort)
"$bt/d8" --release --lib "$pf/android.jar" --min-api 31 --output "$w/stage" $(find "$w/c" -name '*.class' | LC_ALL=C sort)
"$(ls "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin/llvm-strip)" --strip-unneeded -o "$w/stage/lib/$abi/libapp.so" "$so"
resources=$here
if [ -n "${WORDS:-}" ]; then
    python3 "$here/locales.py" "$WORDS" "$w"
    resources=$w/localized; mv "$w/assets" "$w/stage/assets"
fi
# What the app is made from and under which licences, in every package (checks/notices/check.sh keeps the two files true to the tree).
python3 "$here/../../checks/notices/parts.py" put android "$w/stage/assets"
# The manifest as this package has it: the name people see, on the app and on all of it that another app shows (the share sheet, AutoFill, passkeys).
# The preview's name distinguishes it there. A test build keeps the tree's unless VULTI_APP_NAME is set.
mkdir -p "$w/stage/assets/ocr"
for model in det.ort rec.ort en_dict.txt; do
    cp "$here/../ocr/$model" "$w/stage/assets/ocr/"
done
manifest=$w/AndroidManifest.xml
capture=$(python3 "$vb_root/release/names.py" --say CAPTURE) || exit 64
python3 - "$resources/AndroidManifest.xml" "$manifest" "$label" "$capture" <<'PYTHON'
import sys
import xml.etree.ElementTree as ET
source, path, name, capture = sys.argv[1:]
android = 'http://schemas.android.com/apk/res/android'
ET.register_namespace('android', android)
doc = ET.parse(source)
label = '{' + android + '}label'
labels = [node for node in doc.iter() if node.get(label) is not None]
if not labels or doc.find('application').get(label) is None: sys.exit('the manifest names no app')
for node in labels:
    if node.get(label) not in ('Vulti', 'Vulti Blood'): sys.exit('a label this script does not know: ' + node.get(label))
    if name: node.set(label, name)
# https://vulti.org/c is the released app's verified link: the site's assetlinks.json names that app alone. The tree's filter is an ordinary one, which
# Android offers and does not verify (decision 73: a separate app); a build that takes the released app's place (REPLACES_RELEASED=yes) has it verified.
import os
if os.environ.get('VB_KIND') == 'release' and os.environ.get('REPLACES_RELEASED') == 'yes':
    links = [f for f in doc.iter('intent-filter') if any(d.get('{' + android + '}host') == 'vulti.org' for d in f.iter('data'))]
    if len(links) != 1: sys.exit('the manifest has %d filters of vulti.org, not the one this script knows' % len(links))
    links[0].set('{' + android + '}autoVerify', 'true')
if os.environ.get('REPLACES_RELEASED') == 'yes':
    # Its store and its keys are that app's: Place.java reads it.
    ET.SubElement(doc.find('application'), 'meta-data', {'{' + android + '}name': 'com.vulti.blood.released', '{' + android + '}value': 'yes'})
    at, app = '{' + android + '}name', doc.find('application')
    for was, held in (('.Fill', 'VultiAutofillService'), ('.Passkeys', 'VultiCredentialService')):
        found = [n for n in app.findall('service') if n.get(at) == was]
        if len(found) != 1: sys.exit('the manifest has %d services %s, not the one this script knows' % (len(found), was))
        found[0].set(at, 'com.vulti.app.' + held)
    icon = [(a, f) for a in app.findall('activity') for f in a.findall('intent-filter') if any(c.get(at) == 'android.intent.category.LAUNCHER' for c in f.iter('category'))]
    if len(icon) != 1 or icon[0][0].get(at) != '.Main': sys.exit('the manifest has another icon than the one this script knows')
    icon[0][0].remove(icon[0][1])
    alias = ET.SubElement(app, 'activity-alias', {at: 'com.vulti.app.MainActivity', '{' + android + '}targetActivity': 'com.vulti.blood.Main', '{' + android + '}exported': 'true'})
    alias.append(icon[0][1])
# Whether the screens may be pictured: Phone.pictured reads it.
ET.SubElement(doc.find('application'), 'meta-data', {'{' + android + '}name': 'com.vulti.blood.capture', '{' + android + '}value': capture})
if os.environ.get('VB_LOOKS') == '1':
    job = ET.SubElement(doc.find('application'), 'service')
    for k, v in (('name', '.Looks'), ('exported', 'false'), ('permission', 'android.permission.BIND_JOB_SERVICE')): job.set('{' + android + '}' + k, v)
doc.write(path, encoding='utf-8')
PYTHON
# From their folder: a bundle's resource table names each file as aapt2 was given it, and the folder this was built in is nobody's business.
(cd "$resources" && "$bt/aapt2" compile --dir res -o "$w/res.zip")
set -- --replace-version --version-code "$build" --version-name "$version"
# GIVEN_OUT=1: a test build that behaves as one that is given out: no debugging, nothing left by a crash.
[ "$sideload" = yes ] || vb_release || [ -n "${GIVEN_OUT:-}" ] || set -- "$@" --debug-mode
set -- "$@" ${APP_ID:+--rename-manifest-package $APP_ID --rename-resources-package $APP_ID} -I "$pf/android.jar" --manifest "$manifest" "$w/res.zip"
"$bt/aapt2" link "$@" -o "$w/linked.apk"
python3 "$here/pack.py" apk "$w/linked.apk" "$w/stage" "$w/a.apk"
"$bt/zipalign" -f -P 16 4 "$w/a.apk" "$w/b.apk"
"$bt/zipalign" -c -P 16 4 "$w/b.apk"
# The bundle Play takes: the same files as one module `base`, its manifest and resource table as protocol buffers. The library is not packed in what
# Play makes of it and lies on 16 KiB pages, as in the APK.
if [ -n "$aab" ]; then
    "$bt/aapt2" link --proto-format "$@" -o "$w/proto.apk"
    if [ -n "$x64" ]; then
        mkdir -p "$w/stage/lib/x86_64"; "$(ls "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin/llvm-strip)" --strip-unneeded -o "$w/stage/lib/x86_64/libapp.so" "$x64"
    fi
    python3 "$here/pack.py" module "$w/proto.apk" "$w/stage" "$w/base.zip"
    echo '{"optimizations": {"uncompressNativeLibraries": {"enabled": true, "alignment": "PAGE_ALIGNMENT_16K"}}}' > "$w/BundleConfig.json"
    rm -f "$w/raw.aab"
    java -jar "$VB_BUNDLETOOL" build-bundle --modules="$w/base.zip" --config="$w/BundleConfig.json" --output="$w/raw.aab" 2> "$w/bundletool.log" || { cat "$w/bundletool.log" >&2; exit 1; }
    python3 "$here/pack.py" again "$w/raw.aab" "$w/b.aab"
    java -jar "$VB_BUNDLETOOL" validate --bundle="$w/b.aab" > "$w/validate.log" 2>&1 || { cat "$w/validate.log" >&2; exit 1; }
fi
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
elif vb_release; then
    # What was made is what was asked for, read back from the package itself; and nobody signed it.
    "$bt/aapt2" dump badging "$w/b.apk" > "$w/badging"
    grep -q "^package: name='$APP_ID' versionCode='$build' versionName='$version' " "$w/badging" || vb_die "the package is not $APP_ID $version ($build): $(head -1 "$w/badging")"
    grep -qxF "application-label:'$label'" "$w/badging" || vb_die "the package is not called $label"
    grep -qxF "native-code: '$abi'" "$w/badging" && grep -qxF "minSdkVersion:'31'" "$w/badging" && grep -qxF "targetSdkVersion:'36'" "$w/badging" || vb_die "the package is not for API 31 to 36 on $abi"
    if grep -q -e application-debuggable -e testOnly "$w/badging"; then vb_die "the package can be debugged or is marked a test's"; fi
    "$bt/aapt2" dump xmltree --file AndroidManifest.xml "$w/b.apk" > "$w/manifest.txt"
    if grep -q -e 'android:debuggable' -e 'android:testOnly' "$w/manifest.txt"; then vb_die "the manifest speaks of debugging or of tests"; fi
    for f in "$w/b.apk" "$w/b.aab"; do
        if unzip -Z1 "$f" | grep -q -i -e '^META-INF/.*\.\(RSA\|DSA\|EC\|SF\)$' -e '^META-INF/MANIFEST.MF$'; then vb_die "$f is signed"; fi
        if grep -q -a 'APK Sig Block 42' "$f"; then vb_die "$f is signed"; fi
    done
    mv "$w/b.apk" "$out"
else
    [ -f "$w.jks" ] || keytool -genkeypair -keystore "$w.jks" -storepass testing -alias k -keyalg EC -dname CN=test -validity 3650
    "$bt/apksigner" sign --ks "$w.jks" --ks-pass pass:testing --out "$out" "$w/b.apk"
fi
[ -z "$aab" ] || mv "$w/b.aab" "$aab"
ls -l "$out" $aab
