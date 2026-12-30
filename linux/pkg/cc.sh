#!/bin/sh
# cc.sh      the C compiler of the Linux app, by its path: it compiles the toolkit's C, which needs #embed, and drives the link with the lld beside it.
# release/pins names both and their version (CLANG, CLANG_VERSION, LLD). VB_CC_HELD=1 (release/linux.sh) stops at another version; any other build says so and goes on.
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$here/../..; . "$vb_root/release/lib.sh"
other() { [ -z "${VB_CC_HELD:-}" ] || vb_die "$1"; echo "cc.sh: $1: a test build only" >&2; }
cc=$(command -v "$VB_PIN_CLANG") || vb_die "no $VB_PIN_CLANG (release/pins)"
case $("$cc" --version | head -1) in *" $VB_PIN_CLANG_VERSION "*) ;; *) other "$cc is not $VB_PIN_CLANG_VERSION (release/pins)" ;; esac
case $("$VB_PIN_LLD" --version 2> /dev/null) in *" $VB_PIN_CLANG_VERSION"*) ;; *) other "$VB_PIN_LLD is not lld $VB_PIN_CLANG_VERSION (release/pins): another linker gives other bytes" ;; esac
echo "$cc"
