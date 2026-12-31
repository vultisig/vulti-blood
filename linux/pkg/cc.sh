#!/bin/sh
# cc.sh      the C compiler of the Linux app, by its path: it compiles the toolkit's C, which needs #embed, and drives the link with the lld beside it.
# release/pins names both and their SHA-256 (LINUX_CC, LINUX_CC_SHA256, LINUX_LD, LINUX_LD_SHA256). A release that is no rehearsal stops where a pin is empty or
# a file is another one. Every other build takes the pinned one if it is there, and else clang-23.
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$here/../..; . "$vb_root/release/lib.sh"
real=; if vb_release && [ -z "${VB_REHEARSAL:-}" ] && [ -z "${VB_GATE:-}" ]; then real=yes; fi
held() { # PATH SHA256 NAME
    if [ -z "$1" ] || [ -z "$2" ]; then [ -z "$real" ] || vb_die "release/pins has no $3 and $3_SHA256"; return 1; fi
    if [ ! -f "$1" ]; then [ -z "$real" ] || vb_die "$1 is not there (release/pins: $3)"; return 1; fi
    [ "$(sha256sum < "$(readlink -f "$1")" | cut -c1-64)" = "$2" ] || { [ -z "$real" ] || vb_die "$1 is not the pinned file's bytes (release/pins: $3)"; echo "cc.sh: $1 is not the pinned file: a test build only" >&2; }
}
held "${VB_PIN_LINUX_LD:-}" "${VB_PIN_LINUX_LD_SHA256:-}" LINUX_LD || true
if held "${VB_PIN_LINUX_CC:-}" "${VB_PIN_LINUX_CC_SHA256:-}" LINUX_CC; then echo "$VB_PIN_LINUX_CC"; else command -v clang-23 || vb_die "no clang-23"; fi
