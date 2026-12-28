#!/bin/bash
# core.sh build OUT [--clang] [--edit 'sed script' file]    the core as a static library for windows-x64 (ARCH=arm64: windows-arm64), and mac/blood-ffi's own test over it as OUT/test.exe
# core.sh test OUT                                        OUT/test.exe alone, over the library that is there
# core.sh cases OUT [part ...]                              the cases that vulti-ffi (the Rust) answered, both seeds, under Wine. WINE IS NOT WINDOWS.
# The library is mac/blood-ffi/build.sh's, with three lines of it changed on the way: COFF has no --rt-prefix, `nm` is LLVM's,
# and names beginning with `blood$` are the compiler's own, not exports. GEN: mac/differential's
# program (built for Linux). WIN: the tools (windows/pkg/toolchain). `blood` on PATH: the fork's, for --emit staticlib.
set -eu
here=$(cd "$(dirname "$0")" && pwd) root=$(cd "$(dirname "$0")/../.." && pwd) W=${WIN:-/opt/win}; ffi=$root/mac/blood-ffi; what=$1 out=$2; shift 2; [ "${ARCH:-x64}" = arm64 ] && T=aarch64-pc-windows-msvc || T=x86_64-pc-windows-msvc
export BLOOD_CC=$root/windows/pkg/toolchain/cc.sh
export root; case $what in
build) mkdir -p "$out"; out=$(cd "$out" && pwd); [ "$out" != / ]
    w=(); for d in "$ffi"/for-tests/*/; do w+=(--with "$d"); done
    sed "s#^here=.*#here=$ffi root=$root#; s/--rt-prefix vulti_blood //; s#^nm \\(.*\\) | names#$W/mingw/bin/llvm-nm \\1 | grep -vF 'blood\$' | names#" "$ffi/build.sh" > "$out/build-coff.sh"
    sh "$out/build-coff.sh" --target "windows-${ARCH:-x64}" "${w[@]}" "$@" -o "$out"
 ;&
test) out=$(cd "$out" && pwd)
    python3 "$here/test_win.py" "$ffi/test.c" > "$out/test_win.c"
    "$BLOOD_CC" --target=$T -O2 -fms-runtime-lib=dll -fuse-ld=lld -Wno-everything -Wl,/STACK:8388608 -I"$out" "$out/test_win.c" -c -o "$out/test.obj"
    "$BLOOD_CC" --target=$T -O2 -c "$root/windows/ui_shell/c/hypotf.c" -o "$out/hypotf.obj"
    "$BLOOD_CC" --target=$T -fms-runtime-lib=dll -fuse-ld=lld -Wl,/NODEFAULTLIB:libcmt "$out/test.obj" "$out/hypotf.obj" "$out/libvulti_blood.a" -o "$out/test.exe" \
        -lkernel32 -lsynchronization -lbcrypt -lws2_32 -llegacy_stdio_definitions -lmsvcrt -lucrt -lvcruntime ;;
cases) [ $# -gt 0 ] || set -- $(cd "$ffi/broken" && ls ./*.txt | sed 's#^\./##; s/\.txt$//' | grep -v '^threads$')
    one() { p=$1 s=$2 r=$("$GEN" "$s" "${ROUNDS:-1}" "$p" | "$W/wine.sh" "$out/${EXE:-test.exe}" 2>&1 | tr -d '\r')
        echo "$p seed $s: $(grep -E 'wrong$|FAILED|trap' <<< "$r" | tail -1); $(grep '^deepest' <<< "$r")"; }
    export -f one; export W GEN out EXE
    for p in "$@"; do for s in ${SEEDS:-1 2}; do echo "$p $s"; done; done | xargs -P "${JOBS:-3}" -L 1 bash -c 'one "$0" "$1"' ;;
esac
