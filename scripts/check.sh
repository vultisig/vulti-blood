#!/bin/sh
# The one command for a clean checkout: what the root workspace's tests need, then the tests.
#   scripts/check.sh [--slow | --picture-key | --but-picture-key] [--changed <base commit>] [arguments for cargo test]
# 1. Three tests compare the copies of Vulti's reference in the harnesses with Vulti's own files at the pinned commit, read from a clone
#    (VULTI_CLONE, else ../vulti); without one they fail. Where there is none, a mirror of github.com/vultisig/vulti (public, read only) is
#    made in ~/.cache and read; the same mirror gives cargo the reference where cargo has not got it yet.
# 2. scripts/build-blood.sh: the Blood libraries the tests load, and the crypto seam.
# 3. cargo test. About 32 minutes and 5 GB on 4 cores from nothing (reports/speed-of-work).
# --slow: after them, the tests a plain `cargo test` leaves out for their minutes, each by name (23 minutes on 4 cores):
#   vb-picture_key's ten slow lines of the vectors (tests/vectors.rs).
# --picture-key and --but-picture-key: --slow in two halves, for two machines at once. The first is all of vb-picture_key, its ordinary tests (9
#   of the 19 minutes that the workspace's take) and its slow ones; the second is every other package. Neither alone is this check: its last
#   line says what it left out.
# --changed <base>: only the packages the files changed since <base> can reach (scripts/changed.py says which and why, and what it left
#   out); everything, where one file cannot be placed; nothing, where no file reaches a test here. For a gate before a push. With --slow
#   the slow tests run only if their package is among those reached.
# The compiler is release/pins', the one the app is built with (scripts/compiler.sh), and this stops with any other.
set -eu
cd "$(dirname "$0")/.."
slow=; half=; base=; P=vb-picture_key
while :; do case "${1:-}" in
    --slow) slow=1; shift ;;
    --picture-key) slow=1; half=only; shift ;;
    --but-picture-key) slow=; half=but; shift ;;
    --changed) base=${2:?--changed <base commit>}; shift 2 ;;
    *) break ;;
esac; done
. scripts/reference.sh
compiler_is_pinned check || exit 2; export VB_GATE=1; unset VB_BLOOD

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
# BLOOD_STD_STORE stays: it is the pinned compiler's own store (checks/ci/tools.sh), and without it each library compiles std anew.
unset BLOOD_SRC BLOOD_DB BLOOD_JOBS
# Vulti's reference, twice needed: the three tests of 1 read its files at the pinned commit, and cargo builds it as a dependency.
target_is_ours "$(pwd)" || exit 2
reference_for_cargo || exit 2
[ -d "${VULTI_CLONE:-$(pwd)/../vulti}" ] || reference_mirror || exit 2
clone=${VULTI_CLONE:-$(pwd)/../vulti}; [ -d "$clone" ] || clone=$mirror
export VULTI_CLONE="$clone"
if [ "$half" = only ]; then scripts/build-blood.sh picture_key; else scripts/build-blood.sh; fi
# The last line says what ran, for a caller that shows one line.
log=$(mktemp); trap 'rm -f "$log" "$log".*' EXIT
run() { { "$@"; echo $? > "$log.rc"; } 2>&1 | tee -a "$log"; [ "$(cat "$log.rc")" = 0 ]; }
rc=0; ranslow=
# With a list of packages from --changed, each half takes its own out of it; a half that none of them is in runs nothing and says so.
here=$only; without=
case "$half" in
    only) case "$only " in " "|*" -p $P "*) here=" -p $P" ;; *) here=none ;; esac; without=", and WITHOUT every other package" ;;
    but) if [ -z "$only" ]; then here=" --workspace --exclude $P"; else here=$(printf '%s ' "$only" | sed "s/ -p $P / /; s/ *\$//"); [ -n "$here" ] || here=none; fi
        without=", and WITHOUT $P" ;;
esac
# shellcheck disable=SC2086
# The picture key's alone: its ordinary tests and the slow ones each keep two cores of four busy, so the two run side by side, built before. Its tests
# with a limit of time (half a second, 5 and 20) take a tenth of a second at most, beside the others too.
if [ "$half" = only ] && [ "$here" != none ] && [ $# = 0 ] && cargo test $here --no-run; then
    { r=0; cargo test $here || r=$?; echo $r > "$log.a"; } > "$log.one" 2>&1 & one=$!
    { r=0; cargo test $here --test vectors -- --ignored --exact every_side_reproduces_the_slow_vectors || r=$?; echo $r > "$log.b"; } > "$log.two" 2>&1 & two=$!
    wait $one || :; wait $two || :; cat "$log.one" "$log.two" | tee -a "$log"
    [ "$(cat "$log.a")" = 0 ] && [ "$(cat "$log.b")" = 0 ] || rc=1
    slow=; ranslow=1
elif [ "$here" = none ]; then echo "check: no package of this half is reached by this change" | tee -a "$log"; else run cargo test $here "$@" || rc=1; fi
if [ -n "$slow" ]; then
    case "$only " in " "|*" -p vb-picture_key "*)
        run cargo test -p vb-picture_key --test vectors -- --ignored --exact every_side_reproduces_the_slow_vectors || rc=1; ranslow=1 ;;
        *) echo "check: the slow vectors are not run: vb-picture_key is not reached by this change" | tee -a "$log" ;;
    esac
fi
sum=$(awk '/^test result/ { p += $4; f += $6; i += $8 } END { print p + 0 " passed, " f + 0 " failed, " i + 0 " ignored" }' "$log")
[ $rc = 0 ] && word=green || word=FAILED
echo "check: $word: $sum${only:+; packages:$only}${ranslow:+; with the slow tests}$without${not:-}"
exit $rc
