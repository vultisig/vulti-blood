#!/bin/sh
# The one command for a clean checkout: what the root workspace's tests need, then the tests.
#   scripts/check.sh [--slow] [--changed <base commit>] [arguments for cargo test]
# 1. Three tests compare the copies of Vulti's reference in the harnesses with Vulti's own files at the pinned commit, read from a clone
#    (VULTI_CLONE, else ../vulti); without one they fail. Where there is none, a mirror of github.com/vultisig/vulti (public, read only) is
#    made in ~/.cache and read; the same mirror gives cargo the reference where cargo has not got it yet.
# 2. scripts/build-blood.sh: the Blood libraries the tests load, and the crypto seam.
# 3. cargo test. About 32 minutes and 5 GB on 4 cores from nothing (reports/speed-of-work).
# --slow: after them, the tests a plain `cargo test` leaves out for their minutes, each by name (23 minutes on 4 cores):
#   vb-picture_key's ten slow lines of the vectors (tests/vectors.rs).
# --changed <base>: only the packages the files changed since <base> can reach (scripts/changed.py says which and why, and what it left
#   out); everything, where one file cannot be placed; nothing, where no file reaches a test here. For a gate before a push. With --slow
#   the slow tests run only if their package is among those reached.
# The compiler is the one of BLOOD_VERSION, which is not the app's: VB_ROOT_BLOOD=<that blood program> names it where `blood` on PATH is
# another (else PATH, then ~/.blood/bin). Version and store vintage must be BLOOD_VERSION's, or this stops; the build id differs by system
# (BLOOD_VERSION's is the Mac's, #609f4152; Linux x86-64's is #22a8a91f).
set -eu
cd "$(dirname "$0")/.."
slow=; base=
while :; do case "${1:-}" in
    --slow) slow=1; shift ;;
    --changed) base=${2:?--changed <base commit>}; shift 2 ;;
    *) break ;;
esac; done
if [ -n "${VB_ROOT_BLOOD:-}" ]; then
    [ -x "$VB_ROOT_BLOOD" ] || { echo "check: VB_ROOT_BLOOD=$VB_ROOT_BLOOD is no program" >&2; exit 2; }
    PATH="$(cd "$(dirname "$VB_ROOT_BLOOD")" && pwd):$PATH"; export PATH
fi
want=$(sed 's/(#[0-9a-f]*, /(/' BLOOD_VERSION); have=$(PATH="$PATH:$HOME/.blood/bin" blood --version | sed 's/(#[0-9a-f]*, /(/')
[ "$want" = "$have" ] || { echo "check: the compiler is '$have', BLOOD_VERSION wants '$want' (VB_ROOT_BLOOD=<the program>)" >&2; exit 2; }
# On Linux x86-64 also its bytes: the release's own build, as two machines of ours have it from the installer (2026-12-31).
if [ "$(uname -sm)" = "Linux x86_64" ]; then
    sum=$(PATH="$PATH:$HOME/.blood/bin" sh -c 'sha256sum < "$(command -v blood)"' | cut -c1-64)
    [ "$sum" = 00ef5d447d5caaf6ee633e00cf645aeb4904c7fd9f0e381145721d99067bfc88 ] || { echo "check: this blood 0.0.22 is not the release's Linux build (SHA-256 $sum)" >&2; exit 2; }
fi

only=; not=
if [ -n "$base" ]; then
    all=$(python3 -I scripts/changed.py "$base"); said=$(echo "$all" | sed -n 1p)
    # What the change touches that has its tests elsewhere: said in the last line too, so that green is not read as covering it.
    not=$(echo "$all" | sed -n 's/^ELSEWHERE /; NOT tested by this: /p')
    echo "check: since $base: $said$not" >&2
    case "$said" in
        NOTHING) echo "check: nothing of this change reaches the root workspace's tests; none run$not"; exit 0 ;;
        "SOME "*) for p in ${said#SOME }; do only="$only -p $p"; done ;;
        "WHOLE "*) ;;
        *) echo "check: scripts/changed.py said nothing that can be read: everything is run" >&2 ;;
    esac
fi
# What a caller set for another compiler (the gate's 0.0.23 and its toolkit's std store) is not this one's.
unset BLOOD_STD_STORE BLOOD_SRC BLOOD_DB BLOOD_JOBS BLOOD_CACHE_DIR
# Vulti's reference, twice needed: the three tests of 1 read its files at the pinned commit, and cargo builds it as a dependency. 17
# manifests name it by a folder of the Mac it was ported on (file:///Users/dev/Dev/Vulti/vulti), at commits that are on no branch's tip.
# So: a mirror of the public repository in the machine's cache (every commit it has), made when absent, and, for this process alone, git
# told to read both addresses from it. Nothing is written to anyone's git or cargo settings.
mirror=${VB_VULTI_MIRROR:-$HOME/.cache/vulti-mirror.git}
if ! cargo fetch --locked --offline > /dev/null 2>&1 || [ ! -d "${VULTI_CLONE:-$(pwd)/../vulti}" ]; then
    [ -d "$mirror" ] || git clone --quiet --mirror https://github.com/vultisig/vulti "$mirror" \
        || { echo "check: no mirror of github.com/vultisig/vulti could be made at $mirror (VB_VULTI_MIRROR=<one that is there>)" >&2; exit 2; }
fi
if ! cargo fetch --locked --offline > /dev/null 2>&1; then
    n=${GIT_CONFIG_COUNT:-0}
    tell() { export "GIT_CONFIG_KEY_$n=$1" "GIT_CONFIG_VALUE_$n=$2"; n=$((n + 1)); }
    tell "url.$mirror.insteadOf" file:///Users/dev/Dev/Vulti/vulti
    tell "url.$mirror.insteadOf" https://github.com/vultisig/vulti
    tell url.https://github.com/vultisig/vulti-blood.insteadOf https://github.com/vultisig/vulti-blood   # the longer one wins: this repository's own address stays
    export GIT_CONFIG_COUNT=$n CARGO_NET_GIT_FETCH_WITH_CLI=true
    cargo fetch --locked || { echo "check: cargo cannot fetch what Cargo.lock names: the registry (crates.io), or a commit of Vulti that $mirror lacks (git -C $mirror fetch)" >&2; exit 2; }
fi
clone=${VULTI_CLONE:-$(pwd)/../vulti}; [ -d "$clone" ] || clone=$mirror
export VULTI_CLONE="$clone"
scripts/build-blood.sh
# The last line says what ran, for a caller that shows one line.
log=$(mktemp); trap 'rm -f "$log" "$log.rc"' EXIT
run() { { "$@"; echo $? > "$log.rc"; } 2>&1 | tee -a "$log"; [ "$(cat "$log.rc")" = 0 ]; }
rc=0; ranslow=
# shellcheck disable=SC2086
run cargo test $only "$@" || rc=1
if [ -n "$slow" ]; then
    case "$only " in " "|*" -p vb-picture_key "*)
        run cargo test -p vb-picture_key --test vectors -- --ignored --exact every_side_reproduces_the_slow_vectors || rc=1; ranslow=1 ;;
        *) echo "check: the slow vectors are not run: vb-picture_key is not reached by this change" | tee -a "$log" ;;
    esac
fi
sum=$(awk '/^test result/ { p += $4; f += $6; i += $8 } END { print p + 0 " passed, " f + 0 " failed, " i + 0 " ignored" }' "$log")
[ $rc = 0 ] && word=green || word=FAILED
echo "check: $word: $sum${only:+; packages:$only}${ranslow:+; with the slow tests}${not:-}"
exit $rc
