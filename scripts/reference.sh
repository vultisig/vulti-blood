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
