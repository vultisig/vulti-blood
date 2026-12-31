#!/bin/sh
# THE compiler, or stop.      scripts/compiler.sh [who asks]
# release/pins is the one place that names it. Everything that builds Blood asks here first; scripts/compiler-check.sh holds them to it.
#   Linux x86-64: the bytes of `blood` on PATH (else ~/.blood/bin) are BLOOD_COMPILER_SHA256.
#   elsewhere:    its version and vintage are BLOOD and BLOOD_VINTAGE. Upstream's own compiler of that version, which a Mac has as the seed, says the same two,
#                 so where BLOOD_STD_STORE is set that store has to be of the pin's std (release/std.py, BLOOD_STD_SOURCES), which the seed's own is not.
#                 The compiler's bytes are not proven there, and it says so.
# VB_BLOOD=<version>: another one is meant, for a trial. It has to be of that version, and it is said here when it is not the pin; a gate
# (scripts/check.sh, scripts/check-others.sh) takes no trial: VB_GATE=1.
set -eu
here=$(cd "$(dirname "$0")" && pwd); who=${1:-compiler}
pin() { v=$(sed -n "s/^$1=//p" "$here/../release/pins" | head -1); [ -n "$v" ] || { echo "$who: release/pins has no $1" >&2; exit 2; }; printf %s "$v"; }
want=$(pin BLOOD) sum=$(pin BLOOD_COMPILER_SHA256) vintage=$(pin BLOOD_VINTAGE) std=$(pin BLOOD_STD_SOURCES)
PATH="$PATH:$HOME/.blood/bin"
at=$(command -v blood) || { echo "$who: no blood on PATH or in ~/.blood/bin; the pin is $want, $sum (release/pins; checks/ci/tools.sh builds it)" >&2; exit 2; }
have=$("$at" --version 2>/dev/null) || { echo "$who: $at does not run" >&2; exit 2; }
is=
case "$(uname -sm)" in
    "Linux x86_64") got=$(sha256sum < "$at" | cut -c1-64); [ "$got" != "$sum" ] || is="the pin"; why="its bytes are $got, the pin's $sum" ;;
    *) why="the pin is blood $want, store vintage #$vintage"
        case "$have" in "blood $want (#"*"store vintage #$vintage)")
            if [ -z "${BLOOD_STD_STORE:-}" ]; then is="version and vintage of the pin, its bytes not proven (no BLOOD_STD_STORE to look at)"
            else
                got=$(python3 -B "$here/../release/std.py" "$BLOOD_STD_STORE" 2> /dev/null) || got=unread
                if [ "$got" = "$std" ]; then is="version, vintage and std of the pin, its bytes not proven"
                else why="BLOOD_STD_STORE=$BLOOD_STD_STORE is of another std ($got; the pin's is $std)"; fi
            fi ;;
        esac ;;
esac
if [ -n "$is" ]; then echo "$who: $at, $have, $is" >&2; exit 0; fi
if [ -n "${VB_BLOOD:-}" ] && [ -z "${VB_GATE:-}" ]; then
    case "$have" in "blood $VB_BLOOD "*|"blood $VB_BLOOD-"*)
        echo "$who: $at, $have: NOT THE PIN ($why); VB_BLOOD=$VB_BLOOD says it is meant. What comes out says nothing of the app" >&2; exit 0 ;;
    esac
fi
echo "$who: $at is '$have' and not the compiler of release/pins: $why.${VB_GATE:+ A gate takes no other.}" >&2
[ -n "${VB_GATE:-}" ] || echo "$who: VB_BLOOD=<its version> for a trial with another" >&2
exit 1
