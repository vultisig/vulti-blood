#!/bin/bash
# cc.sh      the C compiler that Blood is given (BLOOD_CC) to build for windows-x64 or windows-arm64 on Linux: clang and lld of llvm-mingw, with Microsoft's SDK
# headers and import libraries and this folder's start-up code. WIN: where tools.sh put them. VB_KIND=release (release/lib.sh): C is compiled with
# -DVB_RELEASE -DUI_RELEASE, which leaves out what is for a test alone; such a build has a cache of its own (release/windows.sh), for Blood does not see this flag.
W=${WIN:-/opt/win} here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd); S=$W/sdk/c/Include/10.0.26100.0; link=1 c= win= at=x64 crt=crt rel=; [ "${VB_KIND:-}" != release ] || rel=1
for x in "$@"; do case $x in
 -c) link=;; --version|-dumpmachine|-E|-v|-print*|-###) link=;; *.c) c=1;; *windows-msvc*) win=1; case $x in *aarch64*) at=arm64 crt=crt-arm64;; esac;; esac; done
[ -n "$win" ] || exec "$W/mingw/bin/clang" "$@"
[ -z "$c" ] || set -- -ivfsoverlay "$W/overlay.yaml" -isystem "$here/include" -isystem "$S/ucrt" -isystem "$S/um" -isystem "$S/shared" -isystem "$S/winrt" -fms-extensions -fms-compatibility ${rel:+-DVB_RELEASE -DUI_RELEASE} "$@"
[ -z "$link" ] || set -- "$@" "-L$W/$crt" "-L$W/lib/$at"
exec "$W/mingw/bin/clang" "$@"
