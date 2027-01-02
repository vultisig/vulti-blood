#!/bin/bash
# build-269.sh FOLDER KEYSTORE OUT     the released 26.9's phone and watch app from the public source at the tag, for two x86-64 emulators: OUT/phone-269.apk, OUT/watch-269.apk,
# and OUT/bond.jar. FOLDER/env.sh is checks/android/takeover/tools.sh's. Not in them: tailcat and iroh (the phone then has no way to a relay). Both can be debugged, as
# an emulator has no wrist sensor and is known as a watch only so. The phone has the test's WatchMaker beside the app. Test only, signed with a key thrown away.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); d=$(cd "$1" && pwd); ks=$(realpath "$2"); mkdir -p "$3"; out=$(cd "$3" && pwd); . "$d/env.sh"
COMMIT=fd40ba83ed9e228facafff53b1f6b2c90b1c0f21   # tag v26.9 of github.com/vultisig/vulti
s=$d/v269; [ -d "$s/.git" ] || { git init -q "$s"; git -C "$s" fetch -q --depth 1 https://github.com/vultisig/vulti refs/tags/v26.9; }
git -C "$s" checkout -q -f "$COMMIT"; cd "$s"
B=$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin T=x86_64-linux-android J=$s/bindings/android/jniLibs/x86_64; mkdir -p "$J"
export CC_x86_64_linux_android=$B/${T}31-clang CXX_x86_64_linux_android=$B/${T}31-clang++ AR_x86_64_linux_android=$B/llvm-ar CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER=$B/${T}31-clang
export CARGO_TARGET_X86_64_LINUX_ANDROID_RUSTFLAGS="-C link-arg=-Wl,-z,max-page-size=16384"
rustup target add $T > /dev/null 2>&1; CARGO_TARGET_DIR=$s/target cargo build -q --release --locked --target $T -p vulti-ffi; cp target/$T/release/libvulti_ffi.so "$J/"
python3 - "$here/WatchMaker.kt.txt" << 'P'
import shutil, sys
def sub(p, a, b):
    s = open(p).read(); assert s.count(a) == 1, (p, a); open(p, "w").write(s.replace(a, b))
sub("android/vault/build.gradle.kts", "implementation(files(onnxRuntimeAar))", 'implementation("com.microsoft.onnxruntime:onnxruntime-android:1.32.0")')
sub("android/vault/src/main/AndroidManifest.xml", "</application>", '<activity android:name=".WatchMaker" android:exported="true" android:theme="@style/Theme.Vulti" />\n    </application>')
shutil.copy(sys.argv[1], "android/vault/src/main/java/com/vulti/app/WatchMaker.kt")
open("android/pair.gradle", "w").write('''allprojects { p ->
  p.plugins.withId("com.android.application") { p.extensions.getByName("androidComponents").finalizeDsl { a ->
      a.defaultConfig.ndk.abiFilters.clear(); a.defaultConfig.ndk.abiFilters.add("x86_64") } }
  p.afterEvaluate { p.tasks.matching { it.name == "checkNativeLibs" }.configureEach { enabled = false } } }
''')
P
(cd android && for i in $(seq 12); do ./gradlew --no-daemon -q --init-script pair.gradle :vault:assembleDebug :watch:assembleDebug > "$d/gradle.log" 2>&1 && exit 0
    grep -qE '429|Too Many|disabled due to earlier|Could not (find|resolve|GET|HEAD|download)' "$d/gradle.log" || break; sleep 45; done; grep -E '^e:|went wrong' -A4 "$d/gradle.log" | head -30; exit 1)
bt=$(ls -d "$ANDROID_HOME"/build-tools/*) jar=$(ls "$ANDROID_HOME"/platforms/*/android.jar)
for a in vault:phone watch:watch; do "$bt/apksigner" sign --v4-signing-enabled false --ks "$ks" --ks-pass pass:test-only --out "$out/${a#*:}-269.apk" android/${a%:*}/build/outputs/apk/debug/${a%:*}-debug.apk; "$bt/aapt2" dump badging "$out/${a#*:}-269.apk" | grep -E '^package|native-code'; done
w=$(mktemp -d); javac -nowarn -source 17 -target 17 -cp "$jar" -d "$w" "$here/Bond.java" 2> "$w/log" || { cat "$w/log"; exit 1; }
"$bt/d8" --min-api 33 --lib "$jar" --output "$out/bond.jar" "$w"/*.class; (cd "$out" && sha256sum *)
