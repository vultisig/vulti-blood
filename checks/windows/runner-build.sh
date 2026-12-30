#!/bin/bash
# runner-build.sh OUT   ARCH=x64 or arm64.       on Linux: every program that checks/windows/runner.sh starts on a real Windows, into OUT. After windows/pkg/toolchain/get.sh. WIN: the tools.
# LICENSE: the text for the installer. EXTENSION: the released app's folder extension/. SYMBOLS: windows/ui_shell/symbols.py's font.
# WORDS: optional translations for both the loose program and the installers.
# WINDOWS_BLOOD_25=1: use the patched 0.0.25 blood on PATH for the app,
# helpers and core, with BLOOD_STD_STORE and BLOOD_SRC set by the caller.
# UI_REV or UI_TREE may override the Windows workspace's matching toolkit.
# Keep BLOOD_CACHE_DIR outside any checkout. Each architecture gets its own cache.
# WIN still provides the SDK, linker and CRT as for a stock run.
set -eu; here=$(cd "$(dirname "$0")" && pwd) root=$(cd "$(dirname "$0")/../.." && pwd); export WIN=${WIN:-/opt/win}; mkdir -p "$1"; out=$(cd "$1" && pwd) W=$WIN
export BLOOD_CC=$root/windows/pkg/toolchain/cc.sh BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_JOBS=${BLOOD_JOBS:-4}; t=$(mktemp -d)
# For any PC that Windows 10 and 11 run on: what Blood builds for by itself needs AVX2, which many a cheaper one has not.
export ARCH=${ARCH:-x64}; if [ $ARCH = x64 ]; then T=x86_64-pc-windows-msvc crt=crt; export BLOOD_CPU=${BLOOD_CPU:-x86-64-v2}; else T=aarch64-pc-windows-msvc crt=crt-arm64; unset BLOOD_CPU; fi
c() { "$BLOOD_CC" --target=$T -O2 -fms-runtime-lib=dll -Wno-everything "$@"; }
LIBS="-luser32 -lole32 -loleaut32 -lshell32 -lshlwapi -lsecur32 -lwtsapi32 -luuid -ladvapi32 -lncrypt -lbcrypt -lcrypt32 -lkernel32 -llegacy_stdio_definitions -lmsvcrt -lucrt -lvcruntime"
link() { "$BLOOD_CC" --target=$T -fms-runtime-lib=dll -fuse-ld=lld -Wl,/NODEFAULTLIB:libcmt "$@" $LIBS; }
# Four toolkits' own tests, and nothing else.
for r in 65f5328b18ca099d9223bd291f5f4a16e6881a64 3c1f9dbb434685403a5cdfd09b2113a08de6aa4e f81cf33ecc0d7737615fbbd2ed188653fbaedafd 8dce7591522532dcca8d48fdf7be5f4c1a06170b; do
    n=${r:0:8}; git -C "$W/src-ui" cat-file -e $r 2>/dev/null || git -C "$W/src-ui" fetch -q --depth 1 origin $r; mkdir -p "$t/$n/o"; git -C "$W/src-ui" archive $r pkg/ui | tar -xf - -C "$t/$n"; cp "$here/boom.c" "$t/$n/pkg/ui/"
    for f in boom linux/wayland_stubs win/d3d12_win win/text_win win/shell_win win/uia_win win/smoke_shell_win; do (cd "$t/$n/pkg/ui" && c -std=c23 -DWIN32_LEAN_AND_MEAN -DNOMINMAX -DUNICODE -D_UNICODE -DCOBJMACROS -I. -Iwin -Imac -c -o "$t/$n/o/$(basename $f).o" $f.c); done
    link "$t/$n"/o/*.o -o "$out/smoke-$n.exe" "-Wl,/MAP:$out/smoke-$n.map" -ld3d12 -ldxgi -ldwrite -ldcomp -ldwmapi -limm32 -ldxguid -lgdi32 -luiautomationcore
done; ls -l "$out"; exit 0
# Keep the normal two-compiler runner intact. In local .25 builds use the
# assembled UI for the toolkit smoke test as well as the app.
case ${WINDOWS_BLOOD_25:-0} in
0)
    app_bin=$W/seed app_store=$W/std-ui app_cache=$W/cache/stock
    core_bin=$W/fork/blood core_store=$W/fork/std-store core_cache=$W/cache/fork
    ui=$W/src-ui/pkg/ui
    ;;
1)
    : "${BLOOD_SRC:?set BLOOD_SRC to the fork containing the .25 Windows toolkit}"
    : "${BLOOD_STD_STORE:?set BLOOD_STD_STORE to the patched compiler store}"
    core_bin=$(type -P blood) || { echo "Missing blood on PATH" >&2; exit 1; }
    core_bin=$(realpath "$core_bin")
    case "$("$core_bin" --version)" in
        'blood 0.0.25 '*) ;;
        *) echo "WINDOWS_BLOOD_25 needs patched blood 0.0.25 on PATH" >&2; exit 1 ;;
    esac
    app_bin=$t/bin
    app_store=$(realpath "$BLOOD_STD_STORE")
    test -s "$app_store/sysroot.k2" || { echo "Missing .25 std store at $app_store" >&2; exit 1; }
    export VB_BLOOD=0.0.25
    BLOOD_SRC=$(realpath "$BLOOD_SRC")
    app_cache=$(realpath -m "${BLOOD_CACHE_DIR:-$W/cache}")/windows-0.0.25-$ARCH-${BLOOD_CPU:-default}
    core_store=$app_store core_cache=$app_cache-core
    ui=$t/ws/pkg/ui
    ;;
*) echo "WINDOWS_BLOOD_25 must be 0 or 1" >&2; exit 1 ;;
esac
mkdir -p "$t/bin"; ln -s "$core_bin" "$t/bin/blood"
# The app.
(export PATH=$app_bin:$PATH BLOOD_STD_STORE=$app_store BLOOD_CACHE_DIR=$app_cache
 if [ "${WINDOWS_BLOOD_25:-0}" = 0 ]; then
    export BLOOD_SRC=$W/src-ui UI_REV=$(git -C "$W/src-ui" rev-parse HEAD)
 fi
 "$root/windows/ui_shell/workspace.sh" "$t/ws" > "$t/ws.log" 2>&1 || { tail -20 "$t/ws.log"; exit 1; }
 cd "$t/ws" && blood build app.main --target "windows-$ARCH" -o "$out/vulti.exe" > "$t/app.log" 2>&1 || { grep -v '^warning' "$t/app.log" | head -40; exit 1; }
 bash "$here/keys/build.sh" "$t/ws" "$out/keys-port.exe" > "$t/app.log" 2>&1 || { grep -v '^warning' "$t/app.log" | head -40; exit 1; })
# The helpers: the installer's, and the same that go where a test's variables say.
(export PATH=$app_bin:$PATH BLOOD_STD_STORE=$app_store BLOOD_CACHE_DIR=$app_cache; "$root/windows/ui_shell/helpers.sh" "$out/helpers"; IN_THE_APP=false "$root/windows/ui_shell/helpers.sh" "$out/test-helpers")
[ $ARCH = arm64 ] || for x in vulti.exe helpers/vulti-native-host.exe helpers/vulti-mcp.exe; do n=$("$W/mingw/bin/llvm-objdump" -d --no-show-raw-insn "$out/$x" | awk '$2 ~ /^vzero(all|upper)$/ || /[yz]mm[0-9]/ || ($2 ~ /^v[a-z]/ && /xmm[0-9]/) { n++ } NF > 1 { all++ } END { print (all > 1000 ? n + 0 : "unread") }'); [ "$n" = 0 ] || [ "$BLOOD_CPU" = x86-64-v3 ] || { echo "$x needs AVX: $n places"; exit 1; }; done
cp "$SYMBOLS" "$out/symbols.otf"; cp "$root/windows/pkg/vulti.ico" "$out/"
sh "$root/windows/pkg/extension.sh" "$EXTENSION" "$out/extension"
if [ -n "${WORDS:-}" ]; then
    mkdir -p "$out/words"
    cp "$WORDS/en.json" "$out/words/en.json"
    python3 "$root/blood/i18n/pack.py" "$WORDS" "$out/words.pack"
fi
for v in 0.0.1 0.0.2; do HELPERS=$out/helpers "$root/windows/pkg/installer.sh" "$out/vulti.exe" "$SYMBOLS" "$out/setup-$v.exe" $v > /dev/null; done
# The core, its test, and what the speed table links: the library, the calls by name, the names of the C library that Windows' has not.
(export PATH=$t/bin:$PATH BLOOD_STD_STORE=$core_store BLOOD_CACHE_DIR=$core_cache; "$here/core.sh" build "$t/core" > "$t/core.log" 2>&1 || { tail -30 "$t/core.log"; exit 1; })
cp "$t/core/test.exe" "$out/"; cp "$t/core/libvulti_blood.a" "$out/vulti_blood.lib"
# The same for PCs with AVX2, for the table of speed alone.
[ $ARCH = arm64 ] || (export PATH=$t/bin:$PATH BLOOD_STD_STORE=$core_store BLOOD_CACHE_DIR=$core_cache-v3 BLOOD_CPU=x86-64-v3; "$here/core.sh" build "$t/core3" > "$t/core.log" 2>&1 || { tail -30 "$t/core.log"; exit 1; }; cp "$t/core3/libvulti_blood.a" "$out/vulti_blood_v3.lib")
sed 's/^#include "vb_mac.h"/&\n#include <stddef.h>\nint32_t blood_thread_enter(void); int32_t vulti_blood_thread_enter(void) { return blood_thread_enter(); } int malloc_trim(size_t n) { (void)n; return 0; }/' "$root/mac/differential/speed/shim.c" > "$t/shim.c"
c -I"$t/core" -c "$t/shim.c" -o "$t/shim.o"; c -c "$root/windows/ui_shell/c/posix.c" -o "$t/posix.o"
"$W/mingw/bin/llvm-lib" "/out:$out/speed_shim.lib" "$t/shim.o" "$t/posix.o" "$t/core/hypotf.obj" "$W/$crt/bcryptprimitives.lib"
# The toolkit's own test, and the small programs.
mkdir "$t/smoke"; for f in linux/wayland_stubs win/d3d12_win win/text_win win/shell_win win/uia_win win/smoke_shell_win; do
    (cd "$ui" && c -std=c23 -DWIN32_LEAN_AND_MEAN -DNOMINMAX -DUNICODE -D_UNICODE -DCOBJMACROS -I. -Iwin -Imac -c -o "$t/smoke/$(basename $f).o" $f.c); done
link "$t"/smoke/*.o -o "$out/smoke.exe" -ld3d12 -ldxgi -ldwrite -ldcomp -ldwmapi -limm32 -ldxguid -lgdi32 -luiautomationcore
cp "$root/windows/ui_shell/c/system.c" "$t/"
c -I"$t" -c "$here/reminder.c" -o "$t/r.o"; link "$t/r.o" -o "$out/reminder.exe"
c -c "$here/fault.c" -o "$t/f.o"; link "$t/f.o" -o "$out/fault-control.exe"; c -DWITH -c "$here/fault.c" -o "$t/f.o"; link "$t/f.o" -o "$out/fault.exe"
c -c "$here/cng.c" -o "$t/k.o"; link "$t/k.o" -o "$out/cng.exe"; c -c "$here/caller.c" -o "$t/c.o"; link "$t/c.o" -o "$out/caller.exe" -lws2_32; c -c "$here/as.c" -o "$t/as.o"; link "$t/as.o" -o "$out/as.exe"; c -c "$here/signs.c" -o "$t/signs.o"; link "$t/signs.o" -o "$out/signs.exe" -lversion; c -c "$here/hang.c" -o "$t/h.o"; link "$t/h.o" -o "$out/hang.exe"
ls -l "$out"
