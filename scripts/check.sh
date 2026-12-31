#!/bin/sh
# The one command for a clean checkout: what the root workspace's tests need, then the tests.
#   scripts/check.sh [--slow | --slow-only] [--changed <base commit>] [arguments for cargo test]
# 1. Three tests compare the copies of Vulti's reference in the harnesses with Vulti's own files at the pinned commit, read from a clone
#    (VULTI_CLONE, else ../vulti); without one they fail. Where there is none, a mirror of github.com/vultisig/vulti (public, read only) is
#    made in ~/.cache and read; the same mirror gives cargo the reference where cargo has not got it yet.
# 2. scripts/build-blood.sh: the Blood libraries the tests load, and the crypto seam.
# 3. cargo test. About 32 minutes and 5 GB on 4 cores from nothing (reports/speed-of-work).
# --slow: after them, the tests a plain `cargo test` leaves out for their minutes, each by name (23 minutes on 4 cores):
#   vb-picture_key's ten slow lines of the vectors (tests/vectors.rs).
# --slow-only: those alone, without the tests before them: for a machine of its own beside the one that runs the rest.
# --changed <base>: only the packages the files changed since <base> can reach (scripts/changed.py says which and why, and what it left
#   out); everything, where one file cannot be placed; nothing, where no file reaches a test here. For a gate before a push. With --slow
#   the slow tests run only if their package is among those reached.
# The compiler is the one of BLOOD_VERSION, which is not the app's: VB_ROOT_BLOOD=<that blood program> names it where `blood` on PATH is
# another (else PATH, then ~/.blood/bin). Version and store vintage must be BLOOD_VERSION's and, where BLOOD_VERSION.sha256 has a line for
# this system, its bytes those, or this stops (the build id in BLOOD_VERSION is the Mac's and differs by system).
set -eu
cd "$(dirname "$0")/.."
slow=; onlyslow=; base=
while :; do case "${1:-}" in
    --slow) slow=1; shift ;;
    --slow-only) slow=1; onlyslow=1; shift ;;
    --changed) base=${2:?--changed <base commit>}; shift 2 ;;
    *) break ;;
esac; done
. scripts/reference.sh
compiler_is_pinned || exit 2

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
# Vulti's reference, twice needed: the three tests of 1 read its files at the pinned commit, and cargo builds it as a dependency.
target_is_ours "$(pwd)" || exit 2
reference_for_cargo || exit 2
[ -d "${VULTI_CLONE:-$(pwd)/../vulti}" ] || reference_mirror || exit 2
clone=${VULTI_CLONE:-$(pwd)/../vulti}; [ -d "$clone" ] || clone=$mirror
export VULTI_CLONE="$clone"
if [ -n "$onlyslow" ]; then scripts/build-blood.sh picture_key; else scripts/build-blood.sh; fi
# The last line says what ran, for a caller that shows one line.
log=$(mktemp); trap 'rm -f "$log" "$log.rc"' EXIT
run() { { "$@"; echo $? > "$log.rc"; } 2>&1 | tee -a "$log"; [ "$(cat "$log.rc")" = 0 ]; }
rc=0; ranslow=
# shellcheck disable=SC2086
[ -n "$onlyslow" ] || run cargo test $only "$@" || rc=1
if [ -n "$slow" ]; then
    case "$only " in " "|*" -p vb-picture_key "*)
        run cargo test -p vb-picture_key --test vectors -- --ignored --exact every_side_reproduces_the_slow_vectors || rc=1; ranslow=1 ;;
        *) echo "check: the slow vectors are not run: vb-picture_key is not reached by this change" | tee -a "$log" ;;
    esac
fi
sum=$(awk '/^test result/ { p += $4; f += $6; i += $8 } END { print p + 0 " passed, " f + 0 " failed, " i + 0 " ignored" }' "$log")
[ $rc = 0 ] && word=green || word=FAILED
echo "check: $word: $sum${only:+; packages:$only}${ranslow:+; with the slow tests}${onlyslow:+, and WITHOUT the others}${not:-}"
exit $rc
