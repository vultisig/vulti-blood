#!/bin/sh
# release/elsewhere.sh WHAT OUT THEIRS [THEIRS.named]      makes Android's library on this machine and holds it against the one the Linux release build made.
#   WHAT   phone: libapp.so for arm64-v8a      wear64, wear32: libvulti_blood.a of the watch app for arm64-v8a or armeabi-v7a
#   OUT    a new folder, outside the checkout. The library lies in it afterwards, and BUILT-WITH beside it.
#   THEIRS the Linux build's: work/ws/libapp.so (the one in its .apk was stripped once more: another file, the same code and data), or work/core/ and work/core32/libvulti_blood.a. THEIRS.named: its work/names/libapp.so.named, without
#          which two phone libraries that are not the same can't be compared function by function. It is never published (decision 116).
#          Or the list of their sums, which needs no second file: reports/production/same-code/<version>-<WHAT>.txt, made by `same_code.py --list` on Linux.
# Red unless the machine code is the same: checks/packages/same_code.py says how far it is. Ends with its number, 4 where nothing differs but code that checks/packages/may-differ.txt names.
#
# On a Mac with Apple silicon: Xcode's command line tools, python3, git, 12 GB of disk; `blood` on the path made from release/pins' commit (BLOOD_COMPILER; for wear32
# BLOOD_ARMV7_COMPILER) with BLOOD_STD_STORE and BLOOD_SRC (reports/fork/build-macos.md). NDK and LLVM are fetched by release/pins-mac's sums. Homebrew's LLVM is not
# used: another LLVM makes other code. The names and the version are the environment's and release/version's, as for release/build.sh; the same ones, or it is another program.
# On Linux it does the same with LLVM's own build in the place of Ubuntu's: that is how the recipe was tried (27.12's libapp.so: the same file). Never run on a Mac yet.
# What must be as in release/android.sh: BLOOD_RELEASE_CC=libllvm, which also takes ThinLTO off (a shared library has it otherwise, and then the NDK's linker makes the
# code); nothing of BLOOD_LTO, BLOOD_CPU, BLOOD_DB, BLOOD_CC; --strip-blame for the phone; the pinned toolkit.
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$here/..; VB_KIND=release; export VB_KIND; . "$here/lib.sh"; . "$here/tools.sh"
what=${1:?phone, wear64 or wear32} out=${2:?the folder to make}; theirs=$(cd "$(dirname "${3:?the library of the Linux build}")" && pwd)/$(basename "$3"); named=
[ -z "${4:-}" ] || named=$(cd "$(dirname "$4")" && pwd)/$(basename "$4")
case $what in phone|wear64|wear32) ;; *) vb_die "$what: phone, wear64 or wear32" ;; esac
[ ! -e "$out" ] || vb_die "$out is there already"; mkdir -p "$out"; out=$(cd "$out" && pwd); w=$out/work; mkdir "$w"
vb_clean
while IFS='=' read -r k v; do case $k in ''|'#'*) ;; *) eval "VB_PIN_$k=\$v" ;; esac; done < "$here/pins-mac"
case $(uname -sm) in
    "Darwin arm64") host=darwin-x86_64 llvm=MAC_LLVM cc_sum=$VB_PIN_MAC_NDK_CLANG_SHA256 ld_sum=$VB_PIN_MAC_NDK_LLD_SHA256 st_sum=$VB_PIN_MAC_NDK_STRIP_SHA256; N=$(vb_unpacked MAC_NDK android-ndk-mac) || exit 64 ;;
    "Linux x86_64") host=linux-x86_64 llvm=LINUX_LLVM cc_sum=$VB_PIN_ANDROID_NDK_CLANG_SHA256 ld_sum=$VB_PIN_ANDROID_NDK_LLD_SHA256 st_sum=$VB_PIN_ANDROID_NDK_STRIP_SHA256; N=$(vb_unpacked ANDROID_NDK android-ndk) || exit 64 ;;
    *) vb_die "no tools for $(uname -sm)" ;;
esac
B=$N/toolchains/llvm/prebuilt/$host/bin
grep -q "^Pkg.Revision = $VB_PIN_ANDROID_NDK_VERSION\$" "$N/source.properties" || vb_die "$N is not NDK $VB_PIN_ANDROID_NDK_VERSION"
vb_held "$B/clang-21" "$cc_sum" "the NDK's clang"; vb_held "$B/lld" "$ld_sum" "the NDK's linker"; vb_held "$B/llvm-objcopy" "$st_sum" "the NDK's strip"
# LLVM as a library, linked once from the archives with the linker and the clang that lie beside them. Only the functions that Blood calls are to be found in it
# (release/libllvm-functions); what they need comes with them. How well that link optimises LLVM itself changes how fast it is, not what it makes.
eval "sum=\$VB_PIN_${llvm}_SHA256"; lib=$vb_tools/libLLVM-20.1.2-$(cat "$here/libllvm-functions" | sha256sum | cut -c1-8)-$(printf %s "$sum" | cut -c1-12); case $host in darwin*) lib=$lib.dylib ;; *) lib=$lib.so ;; esac
if [ ! -f "$lib" ]; then
    z=$(vb_fetch "$llvm") || exit 64; l=$vb_tools/llvm-link; rm -rf "$l"; mkdir -p "$l"; tar -xJf "$z" -C "$l" --strip-components 1
    set --; for f in $(cat "$here/libllvm-functions"); do
        if [ $host = linux-x86_64 ]; then set -- "$@" "-Wl,-u,$f"; else set -- "$@" "-Wl,-u,_$f" "-Wl,-exported_symbol,_$f"; fi
    done
    if [ $host = linux-x86_64 ]; then
        echo '{ global: LLVM*; local: *; };' > "$l/map"
        "$l/bin/clang++" -shared -fuse-ld=lld -flto=thin -Wl,--version-script="$l/map" -Wl,--gc-sections "$@" -Wl,--start-group "$l"/lib/libLLVM*.a -Wl,--end-group -lpthread -ldl -lm -lz -l:libzstd.so.1 -l:libxml2.so.2 -o "$lib.part"
    else
        "$l/bin/clang++" -dynamiclib -fuse-ld=lld -flto=thin -isysroot "$(xcrun --show-sdk-path)" -Wl,-dead_strip "$@" "$l"/lib/libLLVM*.a -lz -lxml2 $([ ! -f /opt/homebrew/lib/libzstd.dylib ] || echo /opt/homebrew/lib/libzstd.dylib) -install_name "$lib" -o "$lib.part"
    fi
    python3 -I - "$lib.part" "$here/libllvm-functions" <<'P' || vb_die "the library made of LLVM's archives is not LLVM 20.1.2"
import ctypes, sys
l = ctypes.CDLL(sys.argv[1]); v = [ctypes.c_uint() for _ in range(3)]; l.LLVMGetVersion(*map(ctypes.byref, v))
for f in open(sys.argv[2]).read().split(): getattr(l, f)
sys.exit([x.value for x in v] != [20, 1, 2])
P
    mv "$lib.part" "$lib"; rm -rf "$l"
fi
unset BLOOD_CC BLOOD_LTO BLOOD_NO_LTO BLOOD_CPU BLOOD_DB UI_TREE EMULATOR TEST_KEYS TEST_BROWSER APP_ID ABI
BLOOD_RELEASE_CC=libllvm BLOOD_LIBLLVM=$lib BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_CACHE_DIR=$w/cache ANDROID_NDK_HOME=$N
export BLOOD_RELEASE_CC BLOOD_LIBLLVM BLOOD_TOOLCHAIN_AUTO BLOOD_OFFLINE BLOOD_CACHE_DIR ANDROID_NDK_HOME
vb_toolkit
if [ "$what" = wear32 ]; then VB_BLOOD=$VB_PIN_BLOOD; export VB_BLOOD; [ "$(vb_std_sources)" = "$VB_PIN_BLOOD_STD_SOURCES" ] || vb_die "BLOOD_STD_STORE is of another std (release/pins: BLOOD_STD_SOURCES)"; else vb_compiler; fi
case $what in
    phone)
        VB_PACKAGED=yes; export VB_PACKAGED
        id=$(vb_id VULTI_ANDROID_ID "" "the application id") || exit 64; vb_id VULTI_APP_NAME "" "the name people see" > /dev/null || exit 64
        VULTI_BUNDLE_ID=${VULTI_BUNDLE_ID:-$id} VULTI_HOST_NAME=${VULTI_HOST_NAME:-$id.host}; export VULTI_BUNDLE_ID VULTI_HOST_NAME
        sh "$vb_root/android/ui_shell/workspace.sh" "$w/ws" > "$w/workspace.log" 2>&1 || { tail -20 "$w/workspace.log" >&2; exit 1; }
        sh "$here/named-ndk.sh" "$N" "$w/ndk" "$host"
        (cd "$w/ws" && VB_NAMES=$w/names ANDROID_NDK_HOME=$w/ndk blood build app --emit cdylib --target android-arm64 --strip-blame -o libapp.so) > "$w/blood.log" 2>&1 || { tail -30 "$w/blood.log" >&2; exit 1; }
        ours=$out/libapp.so; mv "$w/ws/libapp.so" "$ours"; n=$w/names/$(sha256sum < "$ours" | cut -c1-16).named; [ -f "$n" ] || vb_die "no link with names of libapp.so" ;;
    wear64|wear32)
        unset VB_PACKAGED; case $what in wear64) t=android-arm64 ;; *) t=android-armv7 ;; esac
        sh "$vb_root/mac/blood-ffi/build.sh" --with android/core --target $t -o "$w/core" > "$w/core.log" 2>&1 || { tail -20 "$w/core.log" >&2; exit 1; }
        ours=$out/libvulti_blood.a; cp "$w/core/libvulti_blood.a" "$ours"; n= ;;
esac
for f in clang-21 lld llvm-objcopy; do vb_made_by "$w" "$f" "$B/$f"; done
vb_built_with "$w/c-compilers" > "$out/BUILT-WITH"; rm -rf "$w/cache"
set -- "$theirs" "$ours" --may-differ "$vb_root/checks/packages/$([ "$what" = phone ] && echo may-differ.txt || echo may-differ-wear.txt)"
case $(head -c 16 "$theirs" | tr -d '\000') in "same_code list 1") named=${named:--} ;; esac
[ -z "$named" ] || [ -z "$n" ] || set -- "$@" --names "$named" "$n"
code=0; python3 -I "$vb_root/checks/packages/same_code.py" "$@" | tee "$out/SAME" || true; grep -qE '^SAME (FILE|CODE AND DATA)' "$out/SAME" || { code=1; ! grep -q '^WHAT IS HELD IS THE SAME' "$out/SAME" || code=4; }
exit $code
