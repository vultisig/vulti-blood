#!/bin/sh
# cc.sh      the C compiler of the Linux app, by its path: it compiles the toolkit's C, which needs #embed, and drives the link with the lld beside it.
# release/pins names it, lld and the two libraries both load (a clang is a small starter: the code comes out of libclang-cpp and libLLVM), each with its SHA-256:
# LINUX_CC, LINUX_LD, LINUX_LIBCLANG, LINUX_LIBLLVM. With VB_CC_HELD=1 (release/linux.sh) other bytes stop the build; any other build says so and goes on.
# Pins without LINUX_CC: by version alone (CLANG, CLANG_VERSION, LLD).
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$here/../..; . "$vb_root/release/lib.sh"
other() { [ -z "${VB_CC_HELD:-}" ] || vb_die "$1"; echo "cc.sh: $1: a test build only" >&2; }
same() { # NAME PATH SHA256
    [ -n "$3" ] || { other "release/pins has no SHA-256 for $1"; return 0; }
    [ -f "$2" ] || { other "$2 is not there (release/pins: $1)"; return 0; }
    [ "$(sha256sum < "$2" | cut -c1-64)" = "$3" ] || other "$2 is not the pinned file's bytes (release/pins: $1)"
}
loads() { # PROGRAM LIBRARY...: it loads these very files, not others found first
    p=$1; shift; [ -f "$p" ] || return 0; got=$(ldd "$p" | awk '{print $3}' | while read -r f; do [ -z "$f" ] || readlink -f "$f"; done)
    for l; do printf '%s\n' "$got" | grep -qxF "$(readlink -f "$l")" || other "$p does not load $l (release/pins)"; done
}
if [ -n "${VB_PIN_LINUX_CC:-}" ]; then
    same LINUX_CC "$VB_PIN_LINUX_CC" "${VB_PIN_LINUX_CC_SHA256:-}"; same LINUX_LD "${VB_PIN_LINUX_LD:-}" "${VB_PIN_LINUX_LD_SHA256:-}"
    same LINUX_LIBCLANG "${VB_PIN_LINUX_LIBCLANG:-}" "${VB_PIN_LINUX_LIBCLANG_SHA256:-}"; same LINUX_LIBLLVM "${VB_PIN_LINUX_LIBLLVM:-}" "${VB_PIN_LINUX_LIBLLVM_SHA256:-}"
    loads "$VB_PIN_LINUX_CC" "${VB_PIN_LINUX_LIBCLANG:-}" "${VB_PIN_LINUX_LIBLLVM:-}"; loads "${VB_PIN_LINUX_LD:-}" "${VB_PIN_LINUX_LIBLLVM:-}"
    # The clang takes the ld.lld of its own folder; that has to be the pinned one.
    [ "$(readlink -f "$(dirname "$VB_PIN_LINUX_CC")/ld.lld")" = "$(readlink -f "${VB_PIN_LINUX_LD:-/}")" ] || other "the ld.lld beside $VB_PIN_LINUX_CC is not ${VB_PIN_LINUX_LD:-named} (release/pins: LINUX_LD)"
    if [ -x "$VB_PIN_LINUX_CC" ]; then echo "$VB_PIN_LINUX_CC"; else command -v clang-23 || vb_die "no clang-23"; fi
    exit 0
fi
cc=$(command -v "$VB_PIN_CLANG") || vb_die "no $VB_PIN_CLANG (release/pins)"
case $("$cc" --version | head -1) in *" $VB_PIN_CLANG_VERSION "*) ;; *) other "$cc is not $VB_PIN_CLANG_VERSION (release/pins)" ;; esac
case $("$VB_PIN_LLD" --version 2> /dev/null) in *" $VB_PIN_CLANG_VERSION"*) ;; *) other "$VB_PIN_LLD is not lld $VB_PIN_CLANG_VERSION (release/pins): another linker gives other bytes" ;; esac
echo "$cc"
