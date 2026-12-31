# Sourced by the checks that a gate runs without a Mac (types.sh, walk.sh), with `here` set. Which Blood they want is the ONE compiler of release/pins:
#   types.sh --compiler      says it, "0.0.27 <the fork's commit> <its SHA-256 on Linux x86-64>", and does nothing else
# With another version they stop: a green of theirs would be told as one of the app that is built. VB_OTHER_BLOOD=yes: another one is meant.
pin() { sed -n "s/^$1=//p" "$here/../../../release/pins"; }
want=$(pin BLOOD); [ -n "$want" ] || { echo "release/pins names no Blood" >&2; exit 2; }
if [ "${1:-}" = --compiler ]; then echo "$want $(pin BLOOD_COMPILER) $(pin BLOOD_COMPILER_SHA256)"; exit 0; fi
case "$(BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 blood --version 2> /dev/null || :)" in
    "blood $want "*) ;;
    *) [ "${VB_OTHER_BLOOD:-}" = yes ] || { echo "$(basename "$0"): wants blood $want of release/pins, not $(blood --version 2> /dev/null || echo none)" >&2; exit 2; } ;;
esac
