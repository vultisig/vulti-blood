#!/bin/sh
# Builds the Blood modules as one shared library for the apps that share the
# Kotlin engine (the Compose desktop app, Android), and the Kotlin bindings.
#
#   scripts/build-desktop.sh [--into <vulti checkout>] [target ...]
#
#   macos-arm64    needs Xcode's clang; the library is run here (below)
#   linux-x64      linked with zig (glibc 2.28, as the app's core); not run here
#   linux-arm64    the same
#   windows-x64    linked with zig against mingw; experimental, never run; only when named
#   android-arm64  scripts/build-android.sh: needs the NDK; not run here
# Default: the first three. With no zig or llvm-ar here, name macos-arm64.
#
#   target/desktop/native/<jna prefix>/   the library, where JNA looks on a classpath
#   target/desktop/jniLibs/arm64-v8a/     Android's
#   target/desktop/kotlin/                Vb<Module>.kt, Vb<Module>Jna.kt and the runtime
#
# --into also copies the libraries to <checkout>/desktop/native/ or
# <checkout>/bindings/android/jniLibs/ (neither in git), and the bindings to
# <checkout>/bindings/kotlin/com/vulti/blood/ (in git).
#
# One package made of all the modules' files, as in build-apple.sh, which says
# why: one library, one runtime. They are taken from the commit VB_REV (default
# HEAD), so that work in progress in blood/ does not get in.
#
# Not built: macos-x64 (Blood 0.0.22's inline assembly does not assemble for
# it) and Android's x86_64 and armeabi-v7a (no such target). There, and
# wherever else there is no library, the app uses the code it had
# (reports/phase-5/desktop-slice.md).
set -eu
cd "$(dirname "$0")/.."
root=$(pwd)
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's
name=vulti_blood
modules="behind list_model health login_page totp genpass password_import"
rev=$(git rev-parse "${VB_REV:-HEAD}")
out=${VB_OUT:-$root/target/desktop}

into=
if [ "${1:-}" = --into ]; then
    into=$(cd "$2" && pwd)
    shift 2
fi
[ $# -gt 0 ] || set -- macos-arm64 linux-x64 linux-arm64

want=$(cat BLOOD_VERSION) have=$(blood --version)
[ "$want" = "$have" ] || { echo "build-desktop: installed '$have', pinned '$want' (BLOOD_VERSION)" >&2; exit 1; }

ANDROID_NDK_HOME=${ANDROID_NDK_HOME:-/opt/homebrew/share/android-commandlinetools/ndk/29.0.14206865}
export ANDROID_NDK_HOME
# llvm-ar and llvm-nm for ELF: the NDK's will do.
llvm=${BLOOD_LLVM_BIN:-$(ls -d "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin 2>/dev/null | head -1)}
rm -rf "$out"
mkdir -p "$out/src" "$out/build"

# package <name> <module ...>: the modules' files side by side in one package.
package() {
    p=$1 pkg=$out/src/$1 caps=
    shift
    mkdir -p "$pkg"
    for m in "$@"; do
        mkdir -p "$pkg/$m"
        for f in $(git ls-tree --name-only "$rev" "blood/$m/" | grep '\.blood$' | grep -v -e '_tests\.blood$' -e '/package\.blood$'); do
            git show "$rev:$f" > "$pkg/$m/$(basename "$f")"
        done
        c=$(git show "$rev:blood/$m/package.blood" | sed -n 's/^ *caps: *\[\(.*\)\].*/\1/p')
        [ -z "$c" ] || caps="$caps${caps:+, }$c"
        git show "$rev:seam/$m.h" > "$out/src/$m.h"
        bindgen/vbgen check "bindgen/schema/$m.toml" "$out/src/$m.h"
    done
    cat > "$pkg/package.blood" <<END
Package {
    name: "$p"
    version: "0.1.0"
    caps: [$caps]
    ffi: Ffi { symbols: ["vb_*"] }
}
END
    echo "namespace $p" > "$pkg/$p.blood"
    (cd "$pkg" && blood check)
}

# build <package> <target> <output>
build() {
    case $2 in
    macos-arm64)
        # Blood's own floor is 15.0; this is its documented way below it.
        (cd "$out/src/$1" && MACOSX_DEPLOYMENT_TARGET=${MACOSX_DEPLOYMENT_TARGET:-14.0} \
            blood build "$1" --release --emit cdylib --target macos-arm64 -o "$3") ;;
    android-arm64)
        (cd "$out/src/$1" && blood build "$1" --release --emit cdylib --target android-arm64 -o "$3") ;;
    linux-*)
        # Blood links a shared library with the system's own C library, which
        # is not here: so its archive, and zig for the link. BLOOD_CPU: the
        # app runs on any x86-64, and Blood's default is x86-64-v3.
        case $2 in *-x64) z=x86_64 ;; *) z=aarch64 ;; esac
        a=$out/build/$2.a
        (cd "$out/src/$1" && BLOOD_CPU=generic BLOOD_LLVM_BIN="$llvm" \
            blood build "$1" --release --emit staticlib --target "$2" -o "$a")
        printf '{ global: vb_*; blood_thread_enter; blood_thread_leave; blood_last_trap_code; blood_last_trap_msg; local: *; };\n' > "$out/build/exports.map"
        zig cc -target $z-linux-gnu.2.28 -shared -s -o "$3" -Wl,--whole-archive "$a" -Wl,--no-whole-archive \
            -Wl,--version-script="$out/build/exports.map" -Wl,--gc-sections -lm -ldl -lpthread ;;
    windows-x64)
        # Blood compiles its objects for MSVC and then lacks Microsoft's import
        # libraries. They are caught at the link and linked with mingw's.
        # Never run on Windows: a library to try, not to ship.
        o=$out/build/windows
        mkdir -p "$o"
        cat > "$out/build/cc" <<END
#!/bin/sh
case "\$1" in @*) for f in \$(tr -d '"' < "\${1#@}"); do case "\$f" in *.o) cp "\$f" "$o/" ;; esac; done ;; esac
exec "$llvm/clang" "\$@"
END
        chmod +x "$out/build/cc"
        (cd "$out/src/$1" && BLOOD_CPU=generic BLOOD_CC="$out/build/cc" \
            blood build "$1" --release --emit cdylib --target windows-x64 -o "$out/build/unused.dll") > "$out/build/windows.log" 2>&1 || true
        echo 'int _fltused = 0;' > "$out/build/fltused.c"
        zig cc -target x86_64-windows-gnu -shared -s -o "$3" "$out/build/fltused.c" "$o"/*.o \
            -lkernel32 -lapi-ms-win-core-synch-l1-2-0 -lbcrypt -lws2_32 ;;
    *) echo "build-desktop: no such target: $2" >&2; exit 1 ;;
    esac
}

# exports <library>: its vb_ functions.
exports() {
    case $1 in
    *.dylib) nm -gU "$1" | awk '{ print substr($NF, 2) }' ;;
    *.dll) "$llvm/llvm-readobj" --coff-exports "$1" | sed -n 's/^ *Name: //p' ;;
    *) "$llvm/llvm-nm" -D --defined-only "$1" | awk '{ sub("@.*", "", $NF); print $NF }' ;;
    esac | grep '^vb_' | sort
}

package $name $modules
for m in $modules; do
    bindgen/vbgen kotlin "bindgen/schema/$m.toml" -o "$out/kotlin" --native jna --library $name > /dev/null
done
sed -n 's/^    external override fun \(vb_[a-z0-9_]*\)(.*/\1/p' "$out"/kotlin/Vb*Jna.kt | sort > "$out/declared"

for t in "$@"; do
    case $t in
    macos-arm64) lib=native/darwin-aarch64/lib$name.dylib ;;
    linux-x64) lib=native/linux-x86-64/lib$name.so ;;
    linux-arm64) lib=native/linux-aarch64/lib$name.so ;;
    windows-x64) lib=native/win32-x86-64/$name.dll ;;
    android-arm64) lib=jniLibs/arm64-v8a/lib$name.so ;;
    *) echo "build-desktop: no such target: $t" >&2; exit 1 ;;
    esac
    mkdir -p "$(dirname "$out/$lib")"
    build $name "$t" "$out/$lib"
    exports "$out/$lib" > "$out/exports"
    diff "$out/declared" "$out/exports"
    echo "$t: $lib, $(wc -l < "$out/exports" | tr -d ' ') functions, $(wc -c < "$out/$lib" | tr -d ' ') bytes"
done

# What the schemas say is what the modules do: that commit's golden vectors
# through the generated Kotlin, over the library for this Mac. The modules with
# a schema that the app does not call are checked the same way, in one of their own.
vectors() {
    n=$1 lib=$2
    shift 2
    for m in "$@"; do
        v=$(git ls-tree --name-only "$rev" vectors/ | grep -E "^vectors/$m\.(tsv|jsonl|txt|bin)$") ||
            { echo "build-desktop: $m has no vectors in $rev" >&2; exit 1; }
        git show "$rev:$v" > "$out/$v"
    done
    bindgen/check-vectors.sh "$lib" "$n" "$out/vectors" "$out/check-$n" "$@"
}
if [ "$(uname -s)-$(uname -m)" = Darwin-arm64 ]; then
    mkdir -p "$out/vectors"
    mac=$out/native/darwin-aarch64/lib$name.dylib
    [ -f "$mac" ] || { mac=$out/build/lib$name.dylib; build $name macos-arm64 "$mac"; }
    vectors $name "$mac" $modules
    package vulti_rest usage code_import item
    build vulti_rest macos-arm64 "$out/build/libvulti_rest.dylib"
    vectors vulti_rest "$out/build/libvulti_rest.dylib" usage code_import item
fi
echo "$rev" > "$out/revision"

if [ -n "$into" ]; then
    [ ! -d "$out/native" ] || { mkdir -p "$into/desktop/native" && cp -R "$out/native/" "$into/desktop/native/"; }
    [ ! -d "$out/jniLibs" ] || { mkdir -p "$into/bindings/android/jniLibs" && cp -R "$out/jniLibs/" "$into/bindings/android/jniLibs/"; }
    rm -rf "$into/bindings/kotlin/com/vulti/blood"
    mkdir -p "$into/bindings/kotlin/com/vulti/blood"
    cp "$out"/kotlin/*.kt "$out/revision" "$into/bindings/kotlin/com/vulti/blood/"
    mv "$into/bindings/kotlin/com/vulti/blood/revision" "$into/bindings/kotlin/com/vulti/blood/REVISION"
fi
