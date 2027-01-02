#!/bin/bash
# runner-build.sh OUT   ARCH=x64 or arm64.       on Linux: every program that checks/windows/runner.sh starts on a real Windows, into OUT. After windows/pkg/toolchain/get.sh. WIN: the tools.
# LICENSE: the text for the installer. EXTENSION: blood/ext/browser, also when it is not said. SYMBOLS: windows/ui_shell/symbols.py's font.
# WORDS: optional translations for both the loose program and the installers.
set -eu; here=$(cd "$(dirname "$0")" && pwd) root=$(cd "$(dirname "$0")/../.." && pwd); export WIN=${WIN:-/opt/win}; export EXTENSION=${EXTENSION:-$root/blood/ext/browser}; mkdir -p "$1"; out=$(cd "$1" && pwd) W=$WIN
export BLOOD_CC=$root/windows/pkg/toolchain/cc.sh BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_JOBS=${BLOOD_JOBS:-4}; t=$(mktemp -d)
# For any PC that Windows 10 and 11 run on: what Blood builds for by itself needs AVX2, which many a cheaper one has not.
export ARCH=${ARCH:-x64}; if [ $ARCH = x64 ]; then T=x86_64-pc-windows-msvc crt=crt; export BLOOD_CPU=${BLOOD_CPU:-x86-64-v2}; else T=aarch64-pc-windows-msvc crt=crt-arm64; unset BLOOD_CPU; fi
c() { "$BLOOD_CC" --target=$T -O2 -fms-runtime-lib=dll -Wno-everything "$@"; }
LIBS="-luser32 -lole32 -loleaut32 -lshell32 -lshlwapi -lsecur32 -lwtsapi32 -luuid -ladvapi32 -lncrypt -lbcrypt -lcrypt32 -lkernel32 -llegacy_stdio_definitions -lmsvcrt -lucrt -lvcruntime"
link() { "$BLOOD_CC" --target=$T -fms-runtime-lib=dll -fuse-ld=lld -Wl,/NODEFAULTLIB:libcmt "$@" $LIBS; }
vb_root=$root; . "$root/release/lib.sh"
# One compiler for the app, its helpers and the core, with its std and the toolkit: get.sh's.
export BLOOD_RELEASE_CC=libllvm BLOOD_LIBLLVM=$VB_PIN_LIBLLVM VB_BLOOD=$VB_PIN_BLOOD PATH=$W/fork:$PATH BLOOD_STD_STORE=$W/fork/std-store BLOOD_SRC=$W/src-ui BLOOD_CACHE_DIR=$W/cache/fork UI_REV=$(git -C "$W/src-ui" rev-parse HEAD) ui=$W/src-ui/pkg/ui
# What needs no Windows: our C beside a made-up one, and the installer's guards.
sh "$root/blood/ui_secure/pictures/callers.sh"; for x in activation browser-path camera-preview extension session; do bash "$here/$x.sh"; done; python3 "$here/machines.py"; python3 "$here/msi_version.py"
# The app.
("$root/windows/ui_shell/workspace.sh" "$t/ws" > "$t/ws.log" 2>&1 || { tail -20 "$t/ws.log"; exit 1; }
 python3 "$root/release/names.py" --check "$t/ws" || exit 1
 # Its own tests, windows/ui_shell/*_tests.blood, which need no Windows: once, with this machine's compiler for C.
 [ $ARCH = arm64 ] || (cd "$t/ws" && env -u BLOOD_CC -u BLOOD_CPU blood test app -k Windows -k Win32 > "$t/tests.log" 2>&1 && grep picked= "$t/tests.log") || { grep -v '^warning' "$t/tests.log" | tail -30; exit 1; }
 export VB_PACKAGED=yes   # what a person is given: without the crash text (release/lib.sh). The programs of tests below keep it.
 cd "$t/ws" && blood build --strip-blame app.main --target "windows-$ARCH" -o "$out/vulti.exe" > "$t/app.log" 2>&1 || { grep -v '^warning' "$t/app.log" | head -40; exit 1; }
 bash "$here/keys/build.sh" "$t/ws" "$out/keys-port.exe" > "$t/app.log" 2>&1 || { grep -v '^warning' "$t/app.log" | head -40; exit 1; })
# The app's own tests as a program for this system.
case " ${ONLY:-tests} " in *" tests "*) bash "$here/cases_app.sh" "$t/ws" "$out" ;; esac
# The helpers: the installer's, and the same that go where a test's variables say.
(VB_PACKAGED=yes "$root/windows/ui_shell/helpers.sh" "$out/helpers"; IN_THE_APP=false "$root/windows/ui_shell/helpers.sh" "$out/test-helpers")
[ $ARCH = arm64 ] || for x in vulti.exe helpers/vulti-native-host.exe helpers/vulti-mcp.exe; do n=$("$W/mingw/bin/llvm-objdump" -d --no-show-raw-insn "$out/$x" | awk '$2 ~ /^vzero(all|upper)$/ || /[yz]mm[0-9]/ || ($2 ~ /^v[a-z]/ && /xmm[0-9]/) { n++ } NF > 1 { all++ } END { print (all > 1000 ? n + 0 : "unread") }'); [ "$n" = 0 ] || [ "$BLOOD_CPU" = x86-64-v3 ] || { echo "$x needs AVX: $n places"; exit 1; }; done
cp "$SYMBOLS" "$out/symbols.otf"; cp "$root/windows/pkg/vulti.ico" "$out/"
sh "$root/windows/pkg/extension.sh" "$EXTENSION" "$out/extension"
if [ -n "${WORDS:-}" ]; then
    mkdir -p "$out/words"
    cp "$WORDS/en.json" "$out/words/en.json"
    python3 "$root/blood/i18n/pack.py" "$WORDS" "$out/words.pack"
fi
# This build, which is also what a person is given to try, and one that says it is the next: what an update does.
v=$(sed -n 's/^VERSION=//p' "$root/release/version"); for x in "setup $v" "setup-next ${v%.*}.$((${v##*.} + 1))"; do set -- $x; MSI=$out/$1.msi HELPERS=$out/helpers "$root/windows/pkg/installer.sh" "$out/vulti.exe" "$SYMBOLS" "$out/$1.exe" $2 > /dev/null; done
case " ${ONLY:-} " in *" past "*) for x in 255 256; do MSI=$out/setup-$x.msi HELPERS=$out/helpers "$root/windows/pkg/installer.sh" "$out/vulti.exe" "$SYMBOLS" "$t/$x.exe" 26.$x > /dev/null; done ;; esac
# What is on people's PCs, by its number (FROM, or these; 0.0.1 is what the packages to try were called): each goes straight to this build. Today's program in it, not the one of then.
case " ${ONLY:-} " in *" from "*) for x in ${FROM:-0.0.1 26.46.4448 26.46.4463 27.3 27.4 27.5}; do MSI=$out/from-$x.msi HELPERS=$out/helpers "$root/windows/pkg/installer.sh" "$out/vulti.exe" "$SYMBOLS" "$out/from-$x.exe" $x > /dev/null; done ;; esac
# The release build of the same commit, as `release/build.sh` makes it, with the names of reports/production/try-it.md: what by_hand.ps1 installs and uses. VULTI_SRC: a clone with v26.9.
(export VB_KIND=release VB_REHEARSAL=1 VULTI_APP_NAME="Vulti Blood" VULTI_BUNDLE_ID=org.vulti.blood VULTI_HOST_NAME=com.vulti.blood.host VULTI_CHROME_ID=- VULTI_EDGE_ID=- VULTI_WINDOWS_UPGRADE_CODE=a3a0d8a5-5a3e-4b0c-9d0e-3c6e0c1b7f52
 sh "$root/release/windows.sh" "$ARCH" "$t/release" > "$t/release.log" 2>&1 || { tail -30 "$t/release.log"; exit 1; }
 python3 "$root/release/check.py" windows "$t/release"/*-setup.exe "$t/release"/*.msi || true)   # said here; release/build.sh is where it stops
# The same look at the test build, which has to find what the release build may not have: else the 0 above says nothing of the two ways a cryptographer has yet to read.
for x in "$out/setup.exe" "$out/setup.msi"; do python3 "$root/release/check.py" windows "$x" > "$t/marks" 2>&1 || true; for m in "iroh may go directly" "all ways at once"; do if grep -q "$m" "$t/marks"; then echo "marks: $(basename "$x") has '$m'"; else echo "marks: FAIL $(basename "$x") has not '$m'"; exit 1; fi; done; tail -1 "$t/marks"; done
(cd "$t/release" && sha256sum *-setup.exe *.msi && stat -c '%s %n' *-setup.exe *.msi)
cp "$t/release"/*-setup.exe "$out/release-setup.exe"; cp "$t/release"/*.msi "$out/release-setup.msi"; rm -rf "$t/release"
case " ${ONLY:-cases speed} " in *" cases "*|*" speed "*)
# The core, its test, and what the speed table links: the library, the calls by name, the names of the C library that Windows' has not.
("$here/core.sh" build "$t/core" > "$t/core.log" 2>&1 || { tail -30 "$t/core.log"; exit 1; })
cp "$t/core/test.exe" "$out/"; cp "$t/core/libvulti_blood.a" "$out/vulti_blood.lib"
# The same for PCs with AVX2, for the table of speed alone.
[ $ARCH = arm64 ] || (export BLOOD_CACHE_DIR=$BLOOD_CACHE_DIR-v3 BLOOD_CPU=x86-64-v3; "$here/core.sh" build "$t/core3" > "$t/core.log" 2>&1 || { tail -30 "$t/core.log"; exit 1; }; cp "$t/core3/libvulti_blood.a" "$out/vulti_blood_v3.lib")
sed 's/^#include "vb_mac.h"/&\n#include <stddef.h>\nint32_t blood_thread_enter(void); int32_t vulti_blood_thread_enter(void) { return blood_thread_enter(); } int malloc_trim(size_t n) { (void)n; return 0; }/' "$root/mac/differential/speed/shim.c" > "$t/shim.c"
c -I"$t/core" -c "$t/shim.c" -o "$t/shim.o"; c -c "$root/windows/ui_shell/c/posix.c" -o "$t/posix.o"
"$W/mingw/bin/llvm-lib" "/out:$out/speed_shim.lib" "$t/shim.o" "$t/posix.o" "$t/core/hypotf.obj" "$W/$crt/bcryptprimitives.lib" ;;
esac
# The toolkit's own test, and the small programs.
mkdir "$t/smoke"; for f in linux/wayland_stubs win/d3d12_win win/text_win win/shell_win win/uia_win win/smoke_shell_win; do
    (cd "$ui" && c -std=c23 -DWIN32_LEAN_AND_MEAN -DNOMINMAX -DUNICODE -D_UNICODE -DCOBJMACROS -I. -Iwin -Imac -c -o "$t/smoke/$(basename $f).o" $f.c); done
link "$t"/smoke/*.o -o "$out/smoke.exe" -ld3d12 -ldxgi -ldwrite -ldcomp -ldwmapi -limm32 -ldxguid -lgdi32 -luiautomationcore
cp "$root/windows/ui_shell/c/system.c" "$t/"
c -I"$t" -c "$here/reminder.c" -o "$t/r.o"; link "$t/r.o" -o "$out/reminder.exe" -ldwmapi
c -c "$here/fault.c" -o "$t/f.o"; link "$t/f.o" -o "$out/fault-control.exe"; c -DWITH -c "$here/fault.c" -o "$t/f.o"; link "$t/f.o" -o "$out/fault.exe"
c -c "$here/begin.c" -o "$t/b.o"; link "$t/b.o" -o "$out/begin.exe" -lgdi32
case " ${ONLY:-} " in *" across "*) "$here/core.sh" build "$t/core" > "$t/core.log" 2>&1 || { tail -30 "$t/core.log"; exit 1; }; c -I"$root/checks/picture-across/win" -I"$t/core" -c "$root/checks/picture-across/cross.c" -o "$t/cr.o"
    c -c "$root/windows/ui_shell/c/posix.c" -o "$t/posix.o"; link "$t/cr.o" "$t/posix.o" "$W/$crt/bcryptprimitives.lib" "$t/core/hypotf.obj" "$t/core/libvulti_blood.a" -o "$out/cross.exe" -lsynchronization -lws2_32 ;; esac
c -c "$here/rings.c" -o "$t/ri.o"; link "$t/ri.o" -o "$out/rings.exe" -lgdi32
c -I"$root/windows/ui_shell/c" -c "$here/front.c" -o "$t/fr.o"; link "$t/fr.o" -o "$out/front.exe" -ldwmapi
cp "$root/windows/ui_shell/c/pictures.c" "$t/"; for x in read read-control; do c -I"$t" $([ $x = read ] || echo -DLEAVES) -c "$here/read.c" -o "$t/re.o"; link "$t/re.o" -o "$out/$x.exe" -lgdi32 -lwindowscodecs -lwinhttp -lruntimeobject -lshcore -lpropsys; done
c -c "$here/hold.c" -o "$t/ho.o"; link "$t/ho.o" -o "$out/hold.exe"
c -c "$here/strike.c" -o "$t/k.o"; link "$t/k.o" -o "$out/strike.exe"
c -c "$here/kill.c" -o "$t/ki.o"; link "$t/ki.o" -o "$out/kill.exe"
c -c "$here/cng.c" -o "$t/k.o"; link "$t/k.o" -o "$out/cng.exe"; c -c "$here/caller.c" -o "$t/c.o"; link "$t/c.o" -o "$out/caller.exe" -lws2_32; c -c "$here/as.c" -o "$t/as.o"; link "$t/as.o" -o "$out/as.exe"; c -c "$here/signs.c" -o "$t/signs.o"; link "$t/signs.o" -o "$out/signs.exe" -lversion; c -c "$here/hang.c" -o "$t/h.o"; link "$t/h.o" -o "$out/hang.exe"
# The released version's own engine and checks/upgrade's driver over it, for moves.py: JVM code, the same for every system. The compiler and the two libraries are tools of the check.
case " ${ONLY:-} " in *" beside "*) (u=$root/checks/upgrade j=$out/moves; mkdir -p "$t/w/jars/shared" "$t/w/lib" "$t/w/v26.9" "$j"
    get() { curl -fsSL --retry 6 --retry-delay 20 -o "$2" "$1"; echo "$3  $2" | sha256sum -c > /dev/null; }
    get https://github.com/JetBrains/kotlin/releases/download/v2.4.21/kotlin-compiler-2.4.21.zip "$t/kotlin.zip" 7cc140e76daf416a0424a5557f99afd7ca89ebd463ea1101261e3e01c33e75cd; unzip -q "$t/kotlin.zip" -d "$t"
    get https://repo1.maven.org/maven2/net/java/dev/jna/jna/5.17.0/jna-5.17.0.jar "$j/jna.jar" b3a9408e7c51e08ef0e3bfcc08f443f6ec0f6191ba8cd7c18d53d2b22e5bdbc0
    get https://repo1.maven.org/maven2/com/google/zxing/core/3.5.3/core-3.5.3.jar "$j/zxing.jar" 8d8064c1636fdaef7189dd9055c7d59950a8940a12f2293956446ec3c109fd82; cp "$j/zxing.jar" "$t/w/lib/zxing-core-3.5.3.jar"
    export JAVA_HOME=${JAVA_HOME_17_X64:-$JAVA_HOME} JNA=$j/jna.jar; export PATH=$JAVA_HOME/bin:$t/kotlinc/bin:$PATH
    git -C "$VULTI_SRC" archive fd40ba83ed9e228facafff53b1f6b2c90b1c0f21 android bindings desktop i18n | tar -x -C "$t/w/v26.9"
    javac -d "$t/w/jars/shared" "$u/Side.java" "$u/Net.java"; sh "$u/jar.sh" engine "$t/w/v26.9" "$t/w/jars/v26.9.jar"; sh "$u/build.sh" "$t/w" v26.9; cp -r "$t"/w/jars/*.jar "$t/w/jars/shared" "$t/w/v26.9/i18n" "$j/") ;; esac
ls -l "$out"; vb_built_with; "$W/mingw/bin/ld.lld" --version
