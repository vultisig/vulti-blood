# Sourced by scripts/check.sh and scripts/check-others.sh: Vulti's reference for cargo and for the tests that read its files.
# 17 manifests name it by a folder of the Mac it was ported on (file:///Users/dev/Dev/Vulti/vulti), at commits that are on no branch's tip.
# So: a mirror of the public repository github.com/vultisig/vulti in the machine's cache (VB_VULTI_MIRROR, else ~/.cache/vulti-mirror.git),
# made when it is needed and absent, and, for this process alone, git told to read both addresses from it. Nothing is written to anyone's
# git or cargo settings.
mirror=${VB_VULTI_MIRROR:-$HOME/.cache/vulti-mirror.git}
reference_mirror() {
    [ -d "$mirror" ] || git clone --quiet --mirror https://github.com/vultisig/vulti "$mirror" \
        || { echo "no mirror of github.com/vultisig/vulti could be made at $mirror (VB_VULTI_MIRROR=<one that is there>)" >&2; return 2; }
}
# In the current folder's workspace: everything Cargo.lock names is there for an offline build, or it is fetched.
reference_for_cargo() {
    cargo fetch --locked --offline > /dev/null 2>&1 && return 0
    reference_mirror || return 2
    if [ -z "${reference_told:-}" ]; then
        n=${GIT_CONFIG_COUNT:-0}
        tell() { export "GIT_CONFIG_KEY_$n=$1" "GIT_CONFIG_VALUE_$n=$2"; n=$((n + 1)); }
        tell "url.$mirror.insteadOf" file:///Users/dev/Dev/Vulti/vulti
        tell "url.$mirror.insteadOf" https://github.com/vultisig/vulti
        tell url.https://github.com/vultisig/vulti-blood.insteadOf https://github.com/vultisig/vulti-blood   # the longer one wins: this repository's own address stays
        export GIT_CONFIG_COUNT=$n CARGO_NET_GIT_FETCH_WITH_CLI=true; reference_told=1
    fi
    cargo fetch --locked || { echo "cargo cannot fetch what $(pwd)/Cargo.lock names: the registry (crates.io), or a commit of Vulti that $mirror lacks (git -C $mirror fetch)" >&2; return 2; }
}
# A target folder belongs to ONE checkout. cargo (1.100) takes a package of the same name in another checkout of this repository for the
# same unit: with one CARGO_TARGET_DIR between two checkouts it reuses the other's build, which links the OTHER checkout's Blood library,
# so a changed module is tested against the other tree's code and passes (seen 2026-12-31: a fault in xchacha's quarter round, green).
# So the folder is marked with the checkout it is of, and one marked for another is refused. $1: this checkout's root.
target_is_ours() {
    t=${CARGO_TARGET_DIR:-$1/target}; mkdir -p "$t"
    case "$(cd "$t" && pwd -P)/" in "$(cd "$1" && pwd -P)"/*) return 0 ;; esac   # inside this checkout: its own
    if [ -f "$t/.checkout" ]; then
        [ "$(cat "$t/.checkout")" = "$1" ] || { echo "the target folder $t holds the builds of another checkout ($(cat "$t/.checkout")): cargo would link that one's libraries. Name another, or remove it" >&2; return 2; }
    else
        [ -z "$(ls -A "$t" 2> /dev/null | head -1)" ] \
            || { echo "the target folder $t has builds in it and no mark of the checkout they are of: remove it, or name another (CARGO_TARGET_DIR)" >&2; return 2; }
        echo "$1" > "$t/.checkout"
    fi
}
# The compiler on PATH (VB_ROOT_BLOOD first, ~/.blood/bin last) is BLOOD_VERSION's: version and store vintage, and where
# BLOOD_VERSION.sha256 has a line for this system, its bytes. Run in the repository's root.
compiler_is_pinned() {
    if [ -n "${VB_ROOT_BLOOD:-}" ]; then
        [ -x "$VB_ROOT_BLOOD" ] || { echo "VB_ROOT_BLOOD=$VB_ROOT_BLOOD is no program" >&2; return 2; }
        PATH="$(cd "$(dirname "$VB_ROOT_BLOOD")" && pwd):$PATH"
    fi
    PATH="$PATH:$HOME/.blood/bin"; export PATH
    command -v blood > /dev/null || { echo "no blood on PATH or in ~/.blood/bin (VB_ROOT_BLOOD=<the program of BLOOD_VERSION>)" >&2; return 2; }
    want=$(sed 's/(#[0-9a-f]*, /(/' BLOOD_VERSION); have=$(blood --version | sed 's/(#[0-9a-f]*, /(/')
    [ "$want" = "$have" ] || { echo "the compiler is '$have', BLOOD_VERSION wants '$want' (VB_ROOT_BLOOD=<the program>)" >&2; return 2; }
    case "$(uname -sm)" in "Linux x86_64") sys=linux-x86_64 ;; *) return 0 ;; esac
    sum=$(sed -n "s/^$sys \\([0-9a-f]\\{64\\}\\)\$/\\1/p" BLOOD_VERSION.sha256 2> /dev/null); [ -n "$sum" ] || return 0
    [ "$(sha256sum < "$(command -v blood)" | cut -c1-64)" = "$sum" ] || { echo "this blood is not the build BLOOD_VERSION.sha256 names for $sys" >&2; return 2; }
}
