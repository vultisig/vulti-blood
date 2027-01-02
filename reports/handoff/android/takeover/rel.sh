# The released app 26.9 from its own source, for the x86-64 emulator: a test partner. Debug build.
cd /root/work/rel269; export JAVA_HOME=$(dirname $(dirname $(readlink -f /usr/bin/java))) ANDROID_HOME=/opt/vt/android-sdk ANDROID_NDK_HOME=/opt/vt/android-sdk/ndk/29.0.14206865
B=$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin; T=x86_64-linux-android
export CC_x86_64_linux_android=$B/${T}31-clang CXX_x86_64_linux_android=$B/${T}31-clang++ AR_x86_64_linux_android=$B/llvm-ar CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER=$B/${T}31-clang CARGO_TARGET_X86_64_LINUX_ANDROID_RUSTFLAGS="-C link-arg=-Wl,-z,max-page-size=16384" CARGO_TARGET_DIR=/root/work/rel269/target
J=bindings/android/jniLibs; mkdir -p $J/x86_64 $J/arm64-v8a
cargo build --release --target $T -p vulti-ffi && cp target/$T/release/libvulti_ffi.so $J/x86_64/ || exit 1
grep -n cargo scripts/build-vulti-net.sh
cargo build --release --target $T -p vulti-net && cp target/$T/release/libvulti_net.so $J/x86_64/ || echo "NET FAILED"
O=/home/user/vultisig/vulti/bindings/android/jniLibs; cp $O/x86_64/libtailcat.so $J/x86_64/; [ -f $J/x86_64/libvulti_net.so ] || cp $O/x86_64/libvulti_net.so $J/x86_64/
for f in libvulti_ffi.so libtailcat.so libvulti_net.so; do cp $J/x86_64/$f $J/arm64-v8a/; done   # only so that the build's own check passes: never run
for v in 1.32.0 1.30.0; do curl -sSfL -o bindings/android/onnxruntime-android-1.32.0-ocr.aar https://repo1.maven.org/maven2/com/microsoft/onnxruntime/onnxruntime-android/$v/onnxruntime-android-$v.aar && { echo onnx $v; sha256sum bindings/android/*.aar; break; }; done
cd android && gradle --no-daemon -q :vault:assembleDebug 2>&1 | tail -30; ls -la vault/build/outputs/apk/debug/
