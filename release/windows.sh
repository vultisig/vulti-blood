#!/bin/sh
# release/windows.sh ARCH OUT      the Windows app as its installer (NSIS, for one account, UNSIGNED: signing is the owner's), ARCH x64 or arm64.
# Called by release/build.sh. Built on Linux, as checks/windows/runner-build.sh builds the programs the workflow tries on a real Windows.
# Needs: blood on the path with BLOOD_SRC (the toolkit's clone) and BLOOD_STD_STORE; WIN (default /opt/win), what windows/pkg/toolchain/get.sh
# fetched (llvm-mingw, the Windows SDK, the start-up code); makensis; wixl, msibuild and faketime for the MSI; python3. BLOOD_CACHE_DIR: a cache to keep between builds; without it a new one.
# In OUT: the installer, and the same files as an MSI. In OUT/work (not for keeping): stage/, the very files the installer holds, and the logs.
# VB_KIND=test (not through build.sh): the same steps for a test build, with the tree's names and the experiment's copy of the browser extension.
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$here/..; VB_PACKAGED=yes; export VB_PACKAGED; . "$here/lib.sh"; . "$here/tools.sh"
arch=${1:?x64 or arm64}; mkdir -p "${2:?the folder for the installer}"; out=$(cd "$2" && pwd)
case $arch in
    # For any PC that Windows 10 and 11 run on: what Blood builds for by itself needs AVX2.
    x64) BLOOD_CPU=x86-64-v2; export BLOOD_CPU ;;
    arm64) unset BLOOD_CPU ;;
    *) vb_die "ARCH is $arch: x64 or arm64" ;;
esac
WIN=${WIN:-/opt/win}; export WIN
for f in mingw/bin/clang mingw/bin/llvm-objdump "sdk/c/um/$arch" overlay.yaml; do [ -e "$WIN/$f" ] || vb_die "$WIN/$f is not there: windows/pkg/toolchain/get.sh fetches the tools"; done
# The C compiler, its linker and archiver, and the libraries that do their work: the pinned bytes, in a release build.
if vb_release; then
    vb_held "$WIN/mingw/$VB_PIN_WIN_CLANG" "$VB_PIN_WIN_CLANG_SHA256" WIN_CLANG
    vb_held "$WIN/mingw/$VB_PIN_WIN_LLD" "$VB_PIN_WIN_LLD_SHA256" WIN_LLD
    vb_held "$WIN/mingw/$VB_PIN_WIN_AR" "$VB_PIN_WIN_AR_SHA256" WIN_AR
    vb_held "$WIN/mingw/$VB_PIN_WIN_LIBCLANG" "$VB_PIN_WIN_LIBCLANG_SHA256" WIN_LIBCLANG
    vb_held "$WIN/mingw/$VB_PIN_WIN_LIBLLVM" "$VB_PIN_WIN_LIBLLVM_SHA256" WIN_LIBLLVM
    m=$WIN/mingw; vb_loads "$m/$VB_PIN_WIN_CLANG" "$m/$VB_PIN_WIN_LIBCLANG" "$m/$VB_PIN_WIN_LIBLLVM"; vb_loads "$m/$VB_PIN_WIN_LLD" "$m/$VB_PIN_WIN_LIBLLVM"; vb_loads "$m/$VB_PIN_WIN_AR" "$m/$VB_PIN_WIN_LIBLLVM"
fi
: "${BLOOD_SRC:?a clone of the fork with the Windows toolkit}" "${BLOOD_STD_STORE:?the store of its std}"
case $(makensis -VERSION 2> /dev/null) in "v$VB_PIN_NSIS"*) ;; *) vb_die "makensis is not $VB_PIN_NSIS (release/pins)" ;; esac
for x in wixl msibuild faketime; do command -v $x > /dev/null || vb_die "no $x: the MSI needs Ubuntu 24.04's wixl, msitools and faketime (reports/windows/tools.md)"; done
# The names, before an hour of building: a release build has them from the environment (release/README.md).
name=$(vb_name NAME); vb_name ID > /dev/null; vb_name HOST > /dev/null
VULTI_WINDOWS_UPGRADE_CODE=$(vb_id VULTI_WINDOWS_UPGRADE_CODE 9c0c64f4-6d2c-4c1e-9f6b-3b1f1c0f7a11 "the MSI's upgrade code"); export VULTI_WINDOWS_UPGRADE_CODE
w=$out/work; rm -rf "$w"; mkdir -p "$w/app" "$w/src"
# For BUILT-WITH.
vb_made_by "$w" cc "$WIN/mingw/$VB_PIN_WIN_CLANG"; vb_made_by "$w" ld "$WIN/mingw/$VB_PIN_WIN_LLD"; vb_made_by "$w" ar "$WIN/mingw/$VB_PIN_WIN_AR"
SOURCE_DATE_EPOCH=$(vb_epoch); BLOOD_CC=$vb_root/windows/pkg/toolchain/cc.sh; ARCH=$arch
# A cache of this kind and processor alone: the C compiler's flags are the wrapper's, which Blood does not see.
if [ -n "${BLOOD_CACHE_DIR:-}" ]; then BLOOD_CACHE_DIR=$(realpath -m "$BLOOD_CACHE_DIR")/windows-$arch-$VB_KIND; else BLOOD_CACHE_DIR=$w/cache; fi
export SOURCE_DATE_EPOCH BLOOD_CC ARCH BLOOD_CACHE_DIR BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_JOBS="${BLOOD_JOBS:-4}" TZ=UTC LC_ALL=C
if vb_release; then how=--release; else how=; fi
# The app and its two helpers.
bash "$vb_root/windows/ui_shell/workspace.sh" "$w/ws" > "$w/ws.log" 2>&1 || { tail -20 "$w/ws.log" >&2; exit 1; }
(cd "$w/ws" && blood build $how ${VB_PACKAGED:+--strip-blame} app.main --target "windows-$arch" -o "$w/app/vulti.exe") > "$w/app.log" 2>&1 || { grep -v '^warning' "$w/app.log" | head -40 >&2; exit 1; }
bash "$vb_root/windows/ui_shell/helpers.sh" "$w/app/helpers"
# As checks/windows/runner-build.sh: nothing in them that an older PC has not.
if [ "$arch" = x64 ]; then for x in vulti.exe helpers/vulti-native-host.exe helpers/vulti-mcp.exe; do
    n=$("$WIN/mingw/bin/llvm-objdump" -d --no-show-raw-insn "$w/app/$x" | awk '$2 ~ /^vzero(all|upper)$/ || /[yz]mm[0-9]/ || ($2 ~ /^v[a-z]/ && /xmm[0-9]/) { n++ } NF > 1 { all++ } END { print (all > 1000 ? n + 0 : "unread") }')
    [ "$n" = 0 ] || vb_die "$x needs AVX: $n places"
done; fi
# The words: the released app's, at the pinned commit. (A test build's browser extension is blood/ext/browser.)
src=$(vb_repo VULTI "$VB_PIN_VULTI_SRC")
git -C "$src" archive "$VB_PIN_VULTI_SRC" i18n/words | tar -xf - -C "$w/src"
py=$(vb_python); "$py" -X utf8 -B "$vb_root/blood/ui_app/words.py" --tables "$w/src/i18n/words" > "$w/words.log" || { cat "$w/words.log" >&2; exit 1; }   # a text with no translation stops the build
"$py" -B "$vb_root/windows/ui_shell/symbols.py" "$vb_root/android/ui_shell/res/drawable" "$w/symbols.otf"
file=$(printf '%s' "$name" | tr 'A-Z ' 'a-z-')-$VB_VERSION-windows-$arch-setup.exe
PATH=$(dirname "$py"):$PATH MSI=$out/${file%-setup.exe}.msi STAGE=$w/stage HELPERS=$w/app/helpers LICENSE=$vb_root/LICENSE WORDS=$w/src/i18n/words \
    bash "$vb_root/windows/pkg/installer.sh" "$w/app/vulti.exe" "$w/symbols.otf" "$out/$file" > "$w/pkg.log" 2>&1 || { tail -20 "$w/pkg.log" >&2; exit 1; }
