#!/bin/sh
# Generates, builds and runs the Swift and Kotlin tests.
#   run-tests.sh          the tests
#   run-tests.sh bench    the overhead per call
# Blood libraries come from target/blood (scripts/build-blood.sh); copies are
# used, as their owners rebuild them. The Rust reference is built with cargo
# into target/m-bindgen. Everything else goes to bindgen/build. With
# ANDROID_NDK_HOME set, the Android libraries and shims are built as well.
set -eu
cd "$(dirname "$0")"
root=$(cd .. && pwd)
b=$(pwd)/build
modules="genpass usage login_page code_import"
JAVA_HOME=${JAVA_HOME:-/opt/homebrew/opt/openjdk/libexec/openjdk.jdk/Contents/Home}
export JAVA_HOME
JNA=${JNA:-$(ls "$HOME"/.gradle/caches/modules-2/files-2.1/net.java.dev.jna/jna/5.17.0/*/jna-5.17.0.jar)}

rm -rf "$b"
mkdir -p "$b/blood" "$b/rust" "$b/jni"
for m in $modules; do
    ./vbgen check schema/$m.toml "$root/seam/$m.h"
    [ -f "$root/target/blood/libvb_$m.dylib" ] || "$root/scripts/build-blood.sh" $m
    ./vbgen check schema/$m.toml "$root/target/blood/vb_$m.h"
    cp "$root/target/blood/libvb_$m.dylib" "$b/blood/"
    ./vbgen swift schema/$m.toml -o "$b/swift" --codec all >/dev/null
    ./vbgen kotlin schema/$m.toml -o "$b/kotlin" --codec all >/dev/null
    # As an app would have it: only the codecs used.
    ./vbgen swift schema/$m.toml -o "$b/swift-app" >/dev/null
    ./vbgen kotlin schema/$m.toml -o "$b/kotlin-app" --native jna >/dev/null
done
# Every type the schema has, over a C library that gives back its input.
./vbgen swift tests/echo.toml -o "$b/swift" --codec all >/dev/null
./vbgen kotlin tests/echo.toml -o "$b/kotlin" --codec all >/dev/null
clang -O2 -Wall -Wextra -Werror -dynamiclib -I "$b/swift/CVbEcho" tests/echo.c \
    -install_name @rpath/libvb_echo.dylib -o "$b/blood/libvb_echo.dylib"
cp "$b/blood/libvb_echo.dylib" "$b/rust/"
python3 tests/cases.py > "$b/cases.tsv"

CARGO_TARGET_DIR=$root/target/m-bindgen
export CARGO_TARGET_DIR
for m in $modules; do
    case $m in usage) f=harness p=vb-harness ;; login_page) f=$m p=vb-login-page ;; code_import) f=$m p=vb-code-import ;; *) f=$m p=vb-$m ;; esac
    if (cd "$root" && cargo build -q --release --offline --locked -p $p 2>"$b/cargo-$m.log"); then
        cp "$CARGO_TARGET_DIR/release/libvb_$f.dylib" "$b/rust/libvb_$m.dylib"
        install_name_tool -id "@rpath/libvb_$m.dylib" "$b/rust/libvb_$m.dylib" 2>/dev/null
        codesign -f -s - "$b/rust/libvb_$m.dylib" 2>/dev/null
    else
        echo "NOTE: $p does not build now ($b/cargo-$m.log): 'Rust reference' below has the Blood library for $m"
        cp "$b/blood/libvb_$m.dylib" "$b/rust/"
    fi
done

includes= libs=
for d in "$b"/swift/CVb*; do includes="$includes -I $d"; done
for m in $modules echo; do libs="$libs -lvb_$m"; done
# One program: which libraries it loads is DYLD_LIBRARY_PATH's to say.
swiftc -O -swift-version 6 -warnings-as-errors $includes "$b"/swift/*.swift tests/swift/main.swift \
    -L "$b/blood" $libs -Xlinker -rpath -Xlinker "$b/blood" -o "$b/swift-test"

swiftc -swift-version 5 -warnings-as-errors -typecheck $includes "$b"/swift-app/*.swift
kotlinc -cp "$JNA" "$b"/kotlin-app/*.kt -d "$b/kotlin-app.jar"
kotlinc -nowarn -cp "$JNA" "$b"/kotlin/*.kt tests/kotlin/Main.kt -d "$b/kotlin-test.jar"
for m in $modules echo; do
    clang -O2 -Wall -Wextra -Wno-unused-parameter -Wno-unused-function -dynamiclib \
        -I "$JAVA_HOME/include" -I "$JAVA_HOME/include/darwin" "$b/kotlin/jni/vb_${m}_jni.c" \
        -L "$b/blood" -lvb_$m -Wl,-rpath,"$b/blood" \
        -Wl,-U,_blood_thread_enter,-U,_blood_last_trap_code,-U,_blood_last_trap_msg -o "$b/jni/libvb_${m}_jni.dylib"
done
STDLIB=$(ls "$(dirname "$(realpath "$(command -v kotlinc)")")"/../libexec/lib/kotlin-stdlib.jar 2>/dev/null ||
    ls /opt/homebrew/opt/kotlin/libexec/lib/kotlin-stdlib.jar)
run_kotlin() {
    "$JAVA_HOME/bin/java" --enable-native-access=ALL-UNNAMED -cp "$b/kotlin-test.jar:$STDLIB:$JNA" "$@"
}

what=${1:-$b/cases.tsv}
rc=0
if [ "$what" != bench ]; then
    # Linked statically, as Vulti's Apple apps link the core. The packages are
    # copied: a build writes beside its sources.
    PATH="$HOME/.blood/bin:$PATH"
    mkdir -p "$b/static"
    inc= arch=
    for m in $modules; do
        cp -R "$root/blood/$m" "$b/static/$m"
        (cd "$b/static/$m" && blood build "$m" --release --emit staticlib --rt-prefix "vb_$m" \
            -o "$b/static/libvb_$m.a" >/dev/null)
        ./vbgen swift schema/$m.toml -o "$b/static/swift" --codec all --link static >/dev/null
        arch="$arch $b/static/libvb_$m.a"
    done
    ./vbgen swift tests/echo.toml -o "$b/static/swift" --codec all --link static >/dev/null
    clang -O2 -c -I "$b/static/swift/CVbEcho" tests/echo.c -o "$b/static/echo.o"
    arch="$arch $b/static/echo.o"
    for d in "$b"/static/swift/CVb*; do inc="$inc -I $d"; done
    swiftc -O -swift-version 6 -warnings-as-errors $inc "$b"/static/swift/*.swift tests/swift/main.swift \
        $arch -Xlinker -dead_strip -o "$b/swift-static"
    # Android, as far as this Mac goes: built and linked, not run.
    if [ -n "${ANDROID_NDK_HOME:-}" ]; then
        mkdir -p "$b/android"
        cc=$(ls "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin/aarch64-linux-android31-clang)
        for m in $modules; do
            (cd "$b/static/$m" && blood build "$m" --release --emit cdylib --target android-arm64 \
                -o "$b/android/libvb_$m.so" >/dev/null)
            "$cc" -O2 -Wall -Wextra -Wno-unused-parameter -Wno-unused-function -shared -fPIC -Wl,--no-undefined \
                "$b/kotlin/jni/vb_${m}_jni.c" -L "$b/android" -lvb_$m -o "$b/android/libvb_${m}_jni.so"
            echo "android-arm64: libvb_$m.so and libvb_${m}_jni.so built and linked"
        done
    fi
    echo "-- linked statically"
    "$b/swift-static" "$what" || rc=1
    echo "-- dynamic libraries"
fi
"$b/swift-test" "$what" || rc=1
DYLD_LIBRARY_PATH="$b/rust" "$b/swift-test" "$what" || rc=1
run_kotlin -Djna.library.path="$b/blood" com.vulti.blood.MainKt "$what" || rc=1
run_kotlin -Djna.library.path="$b/rust" com.vulti.blood.MainKt "$what" || rc=1
run_kotlin -Djava.library.path="$b/jni" -Dvb.test.native=jni com.vulti.blood.MainKt "$what" || rc=1
exit $rc
