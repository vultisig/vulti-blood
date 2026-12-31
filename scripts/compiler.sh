#!/bin/sh
# THE compiler, or stop.      scripts/compiler.sh [who asks]
# release/pins is the one place that names it. Everything that builds Blood asks here first; scripts/compiler-check.sh holds them to it.
#   Linux x86-64: the bytes of `blood` on PATH (else ~/.blood/bin) are BLOOD_COMPILER_SHA256.
#   elsewhere:    its version and the vintage of its std are BLOOD and BLOOD_VINTAGE (the build's own number differs by system).
# VB_BLOOD=<version>: another one is meant, for a trial. It has to be of that version, and it is said here when it is not the pin; a gate
# (scripts/check.sh, scripts/check-others.sh) takes no trial: VB_GATE=1.
set -eu
here=$(cd "$(dirname "$0")" && pwd); who=${1:-compiler}
pin() { v=$(sed -n "s/^$1=//p" "$here/../release/pins" | head -1); [ -n "$v" ] || { echo "$who: release/pins has no $1" >&2; exit 2; }; printf %s "$v"; }
want=$(pin BLOOD) sum=$(pin BLOOD_COMPILER_SHA256) vintage=$(pin BLOOD_VINTAGE)
PATH="$PATH:$HOME/.blood/bin"
at=$(command -v blood) || { echo "$who: no blood on PATH or in ~/.blood/bin; the pin is $want, $sum (release/pins; checks/ci/tools.sh builds it)" >&2; exit 2; }
have=$("$at" --version 2>/dev/null) || { echo "$who: $at does not run" >&2; exit 2; }
is=
case "$(uname -sm)" in
    "Linux x86_64") got=$(sha256sum < "$at" | cut -c1-64); [ "$got" != "$sum" ] || is=1; why="its bytes are $got, the pin's $sum" ;;
    *) case "$have" in "blood $want (#"*"store vintage #$vintage)") is=1 ;; esac; why="the pin is blood $want, store vintage #$vintage" ;;
esac
if [ -n "$is" ]; then echo "$who: $at, $have, the pin" >&2; exit 0; fi
if [ -n "${VB_BLOOD:-}" ] && [ -z "${VB_GATE:-}" ]; then
    case "$have" in "blood $VB_BLOOD "*|"blood $VB_BLOOD-"*)
        echo "$who: $at, $have: NOT THE PIN ($why); VB_BLOOD=$VB_BLOOD says it is meant. What comes out says nothing of the app" >&2; exit 0 ;;
    esac
fi
echo "$who: $at is '$have' and not the compiler of release/pins: $why.${VB_GATE:+ A gate takes no other.}" >&2
[ -n "${VB_GATE:-}" ] || echo "$who: VB_BLOOD=<its version> for a trial with another" >&2
exit 1
