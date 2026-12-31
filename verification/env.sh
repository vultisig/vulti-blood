# Sourced by the scripts here. The compiler and every path come from the environment:
# nothing is looked up in a home folder, and no build hash is compared (it differs by platform).
#
#   blood        on PATH: the core compiler. Its version is the one in ../BLOOD_VERSION,
#                or VB_BLOOD=<version> to try another (as harness-*/build-blood.sh).
#                cic/run.sh builds the proof tools with Blood 0.0.22 on PATH whatever that file
#                says (VB_BLOOD_PROOF=<version> to try another).
#   BLOOD_NET    the compiler for the network packages, version 0.0.23,
#                or VB_BLOOD_NET=<version> to try another.
#   BLOOD_SRC    a clone of github.com/anomalyco/blood that holds the pinned commits
#                (0d07ddcf, f3fc22cb, and fe71aaef of feat/formal-verify for cic/).
#   VULTI_RUST   a clone of github.com/vultisig/vulti that holds 3f6bfc16 (regeneration only).
#   CARGO_HOME   Cargo's folder, default ~/.cargo as Cargo itself has it (vectors, regeneration).
#   VULTI_ROOT   another checkout of this repository to check; default: this one.
vt_here=$(cd "$(dirname "$0")" && pwd)
vt_top=$vt_here
while [ ! -f "$vt_top/BLOOD_VERSION" ] && [ "$vt_top" != / ]; do vt_top=$(dirname "$vt_top"); done

vt_need() { # vt_need NAME what it is
    eval "vt_v=\${$1:-}"
    vt_name=$1; shift
    [ -n "$vt_v" ] || { echo "Set $vt_name: $*" >&2; exit 2; }
}

vt_is() { # vt_is <compiler> <version>
    vt_have=$("$1" --version 2>/dev/null) || { echo "No Blood compiler at '$1'" >&2; exit 2; }
    case "$vt_have" in
        "blood $2 "*) ;;
        *) echo "This is '$vt_have' ($1); the suite is recorded with Blood $2" >&2; exit 2 ;;
    esac
}

vt_core() { # the compiler of the core packages, on PATH
    vt_pinned=$(sed -n 's/^blood \([0-9.]*\) .*/\1/p' "$vt_top/BLOOD_VERSION"); vt_is blood "${VB_BLOOD:-$vt_pinned}"
}

vt_proof() { # the compiler that builds the proof tools of fe71aaef, on PATH
    # Its own pin, not ../BLOOD_VERSION: that source does not build with Blood 0.0.27
    # (std/mem.blood:53, sealed_field_write), whatever the product is built with.
    vt_is blood "${VB_BLOOD_PROOF:-0.0.22}"
}

vt_net() { # the compiler of the network packages, in BLOOD_NET
    vt_need BLOOD_NET "the Blood ${VB_BLOOD_NET:-0.0.23} compiler for the network packages"
    vt_is "$BLOOD_NET" "${VB_BLOOD_NET:-0.0.23}"
}

vt_src() { vt_need BLOOD_SRC "a clone of github.com/anomalyco/blood with the pinned commits"; }
