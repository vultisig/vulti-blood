#!/bin/sh
# The Wear OS app from source, on the Blood core, under an application id of its own (decision 73).
#
#   wear/release.sh --app DIR --pin DIR --core ABI=DIR [--core ABI=DIR] --id ID --label TEXT --version NAME --code N -o DIR
#
#   --app      a checkout of vultisig/vulti at v26.9 (fd40ba83), clean, read only: its Kotlin, words and resources are the app
#   --pin      a checkout at 3f6bfc16, which android/bindings is written for (wear/stubs.py compares the two)
#   --core     arm64-v8a, armeabi-v7a: a folder of mac/blood-ffi/build.sh for that target. An ABI that is not given is not in the app
#   --id       the application id. The owner's to choose, so there is no default. The same as the Blood phone app's, as with the released two:
#              one Play listing holds both, and versions are counted together
#   --label    the name people see. No default: a store takes no second app named Vulti. Letters, digits, spaces, at most 30
#   --code     1 to 999999999, not used before for this id
# Leaves in the folder: watch-unsigned.apk, watch-unsigned.aab (Play takes this), mapping.txt (R8's, to read a stack trace), built.txt.
# Ends with 3 when all is built and looked at but must not be given to people, and says why (NOT FOR PEOPLE); with 1 or 2 when nothing is.
# Every build says on its own pages that it is a TEST BUILD, for test vaults only. release/wear.sh alone says otherwise, by WEAR_SAYS: test, experiment, nothing.
# WEAR_FOR_EMULATOR=yes takes x86_64 too, which nothing has to translate there, and makes it debuggable: without a wrist sensor the released app helps no vault otherwise.
# Signs nothing, uploads nothing, reads no key. Needs ANDROID_HOME (platform 36), ANDROID_NDK_HOME (29.0.14206865), Java 17, python3.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/.." && pwd); app= pin= cores= id= label= version= code= out=
while [ $# -gt 0 ]; do case $1 in
    --app) app=$(cd "$2" && pwd) ;; --pin) pin=$(cd "$2" && pwd) ;; --core) cores="$cores $2" ;; --id) id=$2 ;; --label) label=$2 ;; --version) version=$2 ;; --code) code=$2 ;;
    -o) mkdir -p "$2"; out=$(cd "$2" && pwd) ;; *) echo "release: what is $1?" >&2; exit 2 ;; esac; shift 2; done
no() { echo "release: $*" >&2; exit 1; }
for x in app pin cores id label version code out; do eval "[ -n \"\$$x\" ]" || no "--$x is missing"; done
src=$(sed -n 's/^VULTI_SRC=//p' "$root/release/pins" 2>/dev/null || true); src=${src:-fd40ba83ed9e228facafff53b1f6b2c90b1c0f21}      # release/pins has the number, once it is there
[ "$(git -C "$app" rev-parse HEAD)" = "$src" ] || no "--app is not at $src"
[ "$(git -C "$pin" rev-parse HEAD)" = 3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8 ] || no "--pin is not at 3f6bfc16"
git -C "$app" diff --quiet HEAD || no "--app has changes"
echo "$id" | grep -qE '^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$' || no "$id is no application id"
echo "$label" | grep -qE '^[A-Za-z0-9][A-Za-z0-9 ]{0,29}$' || no "--label: letters, digits and spaces, at most 30"
echo "$code" | grep -qE '^[1-9][0-9]{0,8}$' || no "--code: 1 to 999999999"
# The released app's own id only when the release environment says that this build is to take its place (decision 74), and then as an update of it.
if [ "$id" = org.vulti.app ]; then
    [ "${REPLACES_RELEASED:-}" = yes ] || no "$id is the released app's: the Blood apps are apps of their own (decision 73) unless REPLACES_RELEASED=yes"
    was=$(sed -n 's/^ *versionCode = 1_000_000_000 + \([0-9]*\).*/\1/p' "$app/android/watch/build.gradle.kts"); [ -n "$was" ] || no "the released watch app's version code is not where it was"
    [ "$code" -gt "$was" ] || no "--code: the released 26.9 has $was, an update needs more"
fi
w=$out/work; [ ! -e "$w" ] || no "$w is there already: another folder, or remove it"
mkdir -p "$w/notices"; git clone -q --no-hardlinks "$app" "$w/app"; git -C "$w/app" checkout -q "$src"
abis= people=yes; : > "$w/built-with"
for c in $cores; do
    abi=${c%%=*}; core=${c#*=}
    # Which back end made the core decides the machine code: `<core>/built-with`, written by who built it, goes into built.txt.
    if [ -s "$core/built-with" ]; then sed "s/^/core $abi: /" "$core/built-with" >> "$w/built-with"; else echo "release: NOT FOR PEOPLE: $core/built-with is missing: what built the core is not known" >&2; people=no; fi
    case $abi in arm64-v8a|armeabi-v7a) ;; x86_64) [ "${WEAR_FOR_EMULATOR:-}" = yes ] || no "x86_64 is for WEAR_FOR_EMULATOR=yes alone" ;; *) no "$abi: arm64-v8a or armeabi-v7a" ;; esac
    APP=$app "$here/lib.sh" "$pin" "$core" "$w/lib/$abi/libvulti_ffi.so" "$abi" "$here/calls.txt" > "$w/lib-$abi.log" 2>&1 || { tail -5 "$w/lib-$abi.log"; no "the library for $abi"; }
    # Stripped here, by the pinned NDK: Gradle strips only where it finds an NDK in the SDK's own folder, and packs the library as it is where not.
    mkdir -p "$w/app/bindings/android/jniLibs/$abi"; cp "$w/lib/$abi/libvulti_ffi.so.build/stripped.so" "$w/app/bindings/android/jniLibs/$abi/libvulti_ffi.so"; abis="$abis $abi"
done
# Every library and plugin that Gradle takes, by SHA-256: one that is not in the list, or is another, stops the build.
cp "$here/verification-metadata.xml" "$w/app/android/gradle/"
# The notices the app carries, in its assets.
python3 "$root/checks/notices/parts.py" put wear "$w/notices" || { echo "release: NOT FOR PEOPLE: the app does not carry its notices" >&2; people=no; }
# What the watch keeps, as bytes that are wiped (kept.patch; checks/wear/kept: the stored bytes are the same).
git -C "$w/app" apply "$here/kept.patch" || no "kept.patch does not go onto the released app"
# The phone asks while the watch app is closed: a notification to tap (wake.patch).
git -C "$w/app" apply "$here/wake.patch" || no "wake.patch does not go onto the released app"
git -C "$w/app" add -N android/watch/src/main/java/com/vulti/watch/Wake.kt android/watch/src/main/java/com/vulti/watch/Face.kt android/watch/src/main/res/drawable/ic_face.xml android/vault/src/main/java/com/vulti/engine/CosignHold.kt
says=${WEAR_SAYS:-test}
# Whether the watch's log says when it was asked. A release's does not, but for WEAR_LOG_USE=1: for the owner's own watch, and never published.
# An emulator's build is debuggable: nothing unused is taken out of it, and it is for nobody's wrist.
WEAR_LOG=no; if [ "$says" = test ] || [ "${WEAR_LOG_USE:-}" = 1 ] || [ "${WEAR_FOR_EMULATOR:-}" = yes ]; then WEAR_LOG=yes; fi; export WEAR_LOG
if [ "$says" != nothing ]; then
    python3 - "$(python3 "$here/said.py" --words "$says")" "$w/app/android/watch/src/main/java/com/vulti/watch/WatchActivity.kt" <<'P' || no "the words of a test build"
import sys
p = sys.argv[2]; s = open(p).read()
# On the page that asks whether to help a vault, and on the one that stands there always. Not translated: no reviewed build has it.
if not sys.argv[1]: sys.exit("release: no words")
words = f'\n        Text("{sys.argv[1]}", color = Bad, fontSize = 11.sp, lineHeight = 13.sp, textAlign = TextAlign.Center)'
for line in ("        Line(model.status)", "        Line(line)"):
    if s.count(line + "\n") != 1: sys.exit("release: not once: " + line)
    s = s.replace(line + "\n", line + words + "\n")
open(p, "w").write(s)
P
    echo "release: its pages say: $(python3 "$here/said.py" --words "$says")" >&2
fi
python3 "$here/version-said.py" "$w/app" || no "the version's text"
sh "$root/checks/brand.sh" "$w"/app/android/watch/src/main/res/drawable/ic_launcher_background.xml "$w"/app/android/watch/src/main/res/drawable/ic_launcher_foreground.xml >&2 || no "the icon is not the gold one"
git -C "$w/app" diff > "$w/own.diff"
cat > "$w/label.xml" <<X
<manifest xmlns:android="http://schemas.android.com/apk/res/android" xmlns:tools="http://schemas.android.com/tools"><application android:label="$label" tools:replace="android:label" /></manifest>
X
export WEAR_LABEL="$w/label.xml" WEAR_ID="$id" WEAR_VERSION="$version" WEAR_CODE="$code" WEAR_ABIS="${abis# }" WEAR_NOTICES="$w/notices"
unset VULTI_UPLOAD_STORE_FILE VULTI_UPLOAD_STORE_PASSWORD VULTI_UPLOAD_KEY_ALIAS VULTI_UPLOAD_KEY_PASSWORD || true      # nothing here signs
(cd "$w/app/android" && ./gradlew ${GRADLE_FLAGS:-} --console=plain --init-script "$here/release.gradle" :watch:packageRelease :watch:bundleRelease) > "$w/gradle.log" 2>&1 \
    || { sed -n '/went wrong/,/Try:/p' "$w/gradle.log" | head -20; no "Gradle: $w/gradle.log"; }
b=$w/app/android/watch/build/outputs
cp "$b/apk/release/watch-release-unsigned.apk" "$out/watch-unsigned.apk"
# The bundle with its entries by name: Gradle takes a folder's files in the order the disk gives them, which is another on another machine.
python3 - "$b/bundle/release/watch-release.aab" "$out/watch-unsigned.aab" <<'P'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as a, zipfile.ZipFile(sys.argv[2], "w", zipfile.ZIP_DEFLATED, compresslevel=9) as b:
    if len(a.namelist()) != len(set(a.namelist())): sys.exit("release: the bundle has a name twice")
    for n in sorted(a.namelist()):
        i = zipfile.ZipInfo(n, (1981, 1, 1, 1, 1, 2)); i.compress_type = a.getinfo(n).compress_type; i.create_system = 3; i.external_attr = 0o100644 << 16
        b.writestr(i, a.read(n))
P
cp "$b/mapping/release/mapping.txt" "$out/"
git -C "$w/app" diff | cmp -s - "$w/own.diff" || no "the build changed a source file"
# ---- what came out, looked at and not believed
bt=$(ls -d "$ANDROID_HOME"/build-tools/* | tail -1)
python3 - "$out" "$bt" "$id" "$version" "$code" "$w" "$label" $abis <<'P'
import hashlib, re, subprocess, sys, zipfile
from pathlib import Path
out, bt, id, version, code, w, label, *abis = sys.argv[1:]
die = lambda s: sys.exit(f"release: {s}")
z = zipfile.ZipFile(f"{out}/watch-unsigned.apk"); names = z.namelist()
said = subprocess.run([f"{bt}/aapt2", "dump", "badging", f"{out}/watch-unsigned.apk"], capture_output=True, text=True).stdout
if f"package: name='{id}' versionCode='{1000000000 + int(code)}' versionName='{version}'" not in said: die("another id or version: " + said[:200])
if f"application-label:'{label}'" not in said: die("another name: " + str(re.findall("application-label:.*", said)))
emulator = subprocess.os.environ.get("WEAR_FOR_EMULATOR") == "yes"
if ("application-debuggable" in said) != emulator: die("debuggable, or not, and should be otherwise")
allowed = {"android.permission.BLUETOOTH_CONNECT", "android.permission.BLUETOOTH_SCAN", "android.permission.POST_NOTIFICATIONS", "android.permission.RECEIVE_BOOT_COMPLETED", f"{id}.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"}
asked = set(re.findall(r"uses-permission: name='([^']+)'", said))
if asked != allowed: die(f"permissions: {sorted(asked ^ allowed)}")
have = {n.split("/")[1] for n in names if n.startswith("lib/")}
if have != set(abis): die(f"ABIs {have}")
strip = lambda p: subprocess.run([f"{next(Path(subprocess.os.environ['ANDROID_NDK_HOME']).glob('toolchains/llvm/prebuilt/*/bin'))}/llvm-nm", "-D", "--defined-only", p], capture_output=True, text=True).stdout
for a in abis:
    p = Path(w) / f"check-{a}.so"; p.write_bytes(z.read(f"lib/{a}/libvulti_ffi.so"))
    if p.read_bytes() != Path(f"{w}/lib/{a}/libvulti_ffi.so.build/stripped.so").read_bytes(): die(f"{a}: not the Blood library that was made")
    got = {l.split()[-1].split("@")[0] for l in strip(str(p)).splitlines() if l.strip()}
    want = set(Path(f"{w}/lib/{a}/libvulti_ffi.so.build/wanted").read_text().split())
    if got != want: die(f"{a}: exports {sorted(got ^ want)[:5]}")
if any(n.startswith("META-INF/") and n.endswith((".RSA", ".EC", ".DSA")) for n in names): die("signed")
if any(re.search(r"libtailcat|libvulti_net|ondevice|preview", n) for n in names): die("something that is not the watch's")
text = lambda f: hashlib.sha256(Path(f"{out}/{f}").read_bytes()).hexdigest()
lines = [f"{f}  {Path(f'{out}/{f}').stat().st_size:,} bytes  sha256 {text(f)}" for f in ("watch-unsigned.apk", "watch-unsigned.aab")]
lines += [f"notices: {', '.join(n[7:] for n in names if n.startswith('assets/') and n[7:] in ('LICENSE', 'NOTICE', 'THIRD-PARTY-NOTICES.md')) or 'NONE'}", f"{label}, id {id}, version {version} ({code}), {' '.join(abis)}"]
logs = subprocess.os.environ["WEAR_LOG"] == "yes"; dex = b"".join(z.read(n) for n in names if n.endswith(".dex"))
for s in (b"wake: heard", b"wake: asked", b"wake: quicker", b"watch link: connected", b"near: token"):
    if (s in dex) != logs: die(f"the log of a use: {s.decode()} is {'not ' if logs else ''}in it")
lines += [f"its log says when it was used: {'YES, not to be published' if logs else 'no'}"]
lines += Path(f"{w}/built-with").read_text().splitlines()
Path(f"{out}/built.txt").write_text("\n".join(lines) + "\n"); print("\n".join(lines))
P
python3 "$here/said.py" "$says" "$out/watch-unsigned.apk" "$out/watch-unsigned.aab" || no "what it says it is"
if [ "${WEAR_FOR_EMULATOR:-}" = yes ]; then echo "release: NOT FOR PEOPLE: debuggable, for an emulator (WEAR_FOR_EMULATOR)" >&2; people=no; fi
[ $people = yes ] || { echo "release: NOT FOR PEOPLE, as said above" >&2; exit 3; }
