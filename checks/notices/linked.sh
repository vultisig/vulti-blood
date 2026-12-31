#!/bin/sh
# linked.sh FOLDER [ios mac wasm watch linux windows android wear]      each app's program, compiled on Linux up to its linker, held to the notices both ways, and the
# iPhone's and the watch's calls to Apple's list. Needs the pinned blood with BLOOD_SRC and BLOOD_STD_STORE (checks/ci/tools.sh), and clang-18. A committed tree, or
# VB_REV=HEAD. Some 8 minutes. A linker leaves out more than this knows; what it
# puts in, this has seen. C code of a toolkit or a system's library: the rows with "-" in parts.txt.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); mkdir -p "${1:?a folder}"; out=$(cd "$1" && pwd); shift
[ $# -gt 0 ] || set -- ios mac wasm watch linux windows android wear
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_CC="${BLOOD_CC:-/usr/bin/clang-18}" PYTHONDONTWRITEBYTECODE=1; bad=0
command -v "$BLOOD_CC" > /dev/null || { echo "linked: no $BLOOD_CC" >&2; exit 2; }
"$root/scripts/compiler.sh" notices
# Blood asks where Apple's SDK is and takes nothing out of it (as in ios/ext/lib.sh).
mkdir -p "$out/no-sdk"; export BLOOD_IOS_SDK="$out/no-sdk" BLOOD_WATCHOS_SDK="$out/no-sdk"
say() { "$@" || bad=1; }
calls() { # FOLDER TARGET: Apple's list, from the objects
    find "$1" -name '*.ll' | xargs -P 4 -I{} "$BLOOD_CC" --target="$2" -O0 -w -c -x ir {} -o {}.o
    find "$1" -name '*.ll.o' | xargs python3 "$root/apple-store/privacy.py" calls
}
for p in "$@"; do
    w=$out/$p; rm -rf "${w:?}"; mkdir "$w"; echo "== $p"
    case $p in
    ios) sh "$root/ios/ui_shell/workspace.sh" "$w/ws" > /dev/null
        (cd "$w/ws" && blood build app --target ios-arm64 --emit staticlib,ir -o "$w/ir")
        say python3 "$here/parts.py" linked ios "$w/ir" --exact; say calls "$w/ir" arm64-apple-ios17.4 ;;
    mac) VB_FOR=macos sh "$root/blood/ui_app/workspace.sh" "$w/ws" > /dev/null
        (cd "$w/ws" && blood build app.main --release --target macos-arm64 --emit ir -o "$w/ir")
        say python3 "$here/parts.py" linked mac "$w/ir" --exact ;;
    wasm) cp -R "$root/web-demo/page" "$w/page"      # the checkout's own page stays as it is
        VB_PAGE="$w/page" sh "$root/web-demo/build.sh" "$w/ws" > "$w/log" 2>&1 || { tail -20 "$w/log" >&2; exit 1; }
        grep '^notices:' "$w/log"; ! grep -q 'not linked, and' "$w/log" || bad=1 ;;
    watch) # Its library as mac/blood-ffi/build.sh puts it together; the last step there, on a Mac alone, is left out.
        sh "$root/mac/blood-ffi/build.sh" --target watchos-arm64 -o "$w/lib" > "$w/log" 2>&1 || [ -f "$w/lib/src/vulti_mac/package.blood" ] || { tail -20 "$w/log" >&2; exit 1; }
        (cd "$w/lib/src/vulti_mac" && blood build vulti_mac --release --target watchos-arm64 --emit staticlib,ir -o "$w/ir")
        say python3 "$here/parts.py" linked watch "$w/ir" --exact; say calls "$w/ir" arm64-apple-watchos26.0 ;;
    linux) sh "$root/linux/ui_shell/workspace.sh" "$w/ws" > /dev/null; (cd "$w/ws" && blood build app.main --release --emit ir -o "$w/ir")
        say python3 "$here/parts.py" linked linux "$w/ir" --exact ;;
    windows) bash "$root/windows/ui_shell/workspace.sh" "$w/ws" > /dev/null 2>&1; (cd "$w/ws" && blood build app.main --target windows-x64 --emit ir -o "$w/ir")
        say python3 "$here/parts.py" linked windows "$w/ir" --exact ;;
    android) sh "$root/android/ui_shell/workspace.sh" "$w/ws" > /dev/null; (cd "$w/ws" && blood build app --target android-arm64 --emit staticlib,ir -o "$w/ir")
        say python3 "$here/parts.py" linked android "$w/ir" --exact ;;
    wear) sh "$root/mac/blood-ffi/build.sh" --with "$root/android/core" --target android-arm64 -o "$w/lib" > "$w/log" 2>&1 || { tail -20 "$w/log" >&2; exit 1; }
        (cd "$w/lib/src/vulti_mac" && blood build vulti_mac --release --target android-arm64 --emit staticlib,ir -o "$w/ir")
        say python3 "$here/parts.py" linked wear "$w/ir" --exact ;;
    *) echo "linked: which is $p?" >&2; exit 2 ;;
    esac
done
[ $bad = 0 ] || { echo "linked: NOT as the notices say" >&2; exit 1; }
echo "linked: $*: every linked part has its notice, and no notice is for a part not linked"
