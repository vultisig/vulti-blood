#!/bin/bash
# build-269.sh FOLDER KEYSTORE OUT.apk     the released app 26.9 from its public source at the tag, for an x86-64 emulator, with the test's Maker in it.
# FOLDER/env.sh is tools.sh's. Debug build; signed with the throwaway key given, which ours is signed with too. Needs Rust, Go, a JDK and Gradle.
# ONNX Runtime is the Maven package (only the card scanner uses it), not the small build of the released app.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); d=$(cd "$1" && pwd); ks=$(realpath "$2"); out=$(realpath -m "$3"); . "$d/env.sh"
COMMIT=fd40ba83ed9e228facafff53b1f6b2c90b1c0f21   # tag v26.9 of github.com/vultisig/vulti
AAR=https://repo1.maven.org/maven2/com/microsoft/onnxruntime/onnxruntime-android/1.32.0/onnxruntime-android-1.32.0.aar AAR_SHA256=8e8dbb412ed4939675a157702f0c1e3621b436a645af7f7244536ac20bfad628
s=$d/v269; [ -d "$s/.git" ] || git init -q "$s"
git -C "$s" cat-file -e "$COMMIT^{commit}" 2> /dev/null || git -C "$s" fetch -q --depth 1 https://github.com/vultisig/vulti refs/tags/v26.9
git -C "$s" checkout -q -f "$COMMIT"; cd "$s"
B=$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin T=x86_64-linux-android J=$s/bindings/android/jniLibs/x86_64; mkdir -p "$J"
export CC_x86_64_linux_android=$B/${T}31-clang CXX_x86_64_linux_android=$B/${T}31-clang++ AR_x86_64_linux_android=$B/llvm-ar CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER=$B/${T}31-clang
export CARGO_TARGET_X86_64_LINUX_ANDROID_RUSTFLAGS="-C link-arg=-Wl,-z,max-page-size=16384"
rustup target add $T > /dev/null 2>&1
CARGO_TARGET_DIR=$s/target cargo build -q --release --locked --target $T -p vulti-ffi; cp target/$T/release/libvulti_ffi.so "$J/"
CARGO_TARGET_DIR=$s/target-net cargo build -q --release --locked --lib --manifest-path crates/vulti-net/Cargo.toml --target $T; cp target-net/$T/release/libvulti_net.so "$J/"
# tailcat by the released app's own script, for this one machine.
mkdir -p target/tailcat; t=target/tailcat/src; [ -d $t/.git ] || git clone -q --depth 1 --branch v0.8.0 https://github.com/tailscale/tailcat $t
[ "$(git -C $t rev-parse HEAD)" = "$(sed -n 's/^commit=//p' scripts/build-tailcat.sh)" ]
(cd $t && CGO_ENABLED=1 GOOS=android GOARCH=amd64 CC=$B/${T}24-clang go build -buildmode=c-shared -tags "$(cat build-tags.txt)" -ldflags "-s -w" -o "$J/libtailcat.so" ./cmd/libtailcat); rm -f "$J/libtailcat.h"
a=bindings/android/onnxruntime-android-1.32.0-ocr.aar; [ -s $a ] || curl -fsSL --retry 8 --retry-all-errors --proto '=https' -o $a "$AAR"; echo "$AAR_SHA256  $a" | sha256sum -c --quiet
m=android/vault/src/main; cp "$here/Maker.kt.txt" $m/java/com/vulti/app/Maker.kt
python3 - $m/AndroidManifest.xml << 'P'
import sys
p = sys.argv[1]; s = open(p).read(); assert s.count("</application>") == 1
open(p, "w").write(s.replace("</application>", '<activity android:name=".Maker" android:exported="true" android:taskAffinity="test.maker" android:excludeFromRecents="true" android:theme="@style/Theme.Vulti" />\n    </application>'))
P
# The released build's check asks for the phone's own libraries, which an emulator does not need; those for it were just made above.
(cd android && for i in 1 2 3 4 5 6 7 8 9 10; do ${GRADLE:-./gradlew} --no-daemon -q :vault:assembleDebug -x :vault:checkNativeLibs > "$d/gradle.log" 2>&1 && exit 0; grep -qE '429|Too Many|disabled due to earlier|Could not (find|resolve|GET|HEAD|download)' "$d/gradle.log" || break; sleep 45; done; tail -30 "$d/gradle.log"; exit 1)
cp android/vault/build/outputs/apk/debug/vault-debug.apk "$d/vault-debug.apk"
bt=$(ls -d "$ANDROID_HOME"/build-tools/*); "$bt/apksigner" sign --ks "$ks" --ks-pass pass:test-only --out "$out" "$d/vault-debug.apk"; rm -f "$out.idsig"
"$bt/aapt2" dump badging "$out" | grep -E '^package|native-code'; "$bt/apksigner" verify --print-certs "$out" | grep -m1 SHA-256; sha256sum "$out"
# The same once more under ours' own number (HIGH), which Android takes as an ordinary update over ours: HIGH_OUT.
[ -z "${HIGH:-}" ] || { [ "$(grep -c 'versionCode = 9$' android/vault/build.gradle.kts)" = 1 ]; sed -i "s/versionCode = 9$/versionCode = $HIGH/" android/vault/build.gradle.kts
    (cd android && ./gradlew --no-daemon -q :vault:assembleDebug -x :vault:checkNativeLibs > "$d/gradle.log" 2>&1) || { tail -30 "$d/gradle.log"; exit 1; }
    "$bt/apksigner" sign --ks "$ks" --ks-pass pass:test-only --out "$HIGH_OUT" android/vault/build/outputs/apk/debug/vault-debug.apk; rm -f "$HIGH_OUT.idsig"; "$bt/aapt2" dump badging "$HIGH_OUT" | grep '^package'; }
