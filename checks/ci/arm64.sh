#!/bin/bash
# The core library for arm64 Linux against the Rust's answers, on a real arm64 machine (until now under qemu: hours).
#   arm64.sh make <folder>    on x86-64, after checks/ci/tools.sh and core-tools.sh: the library by the pinned compiler for arm64, by both back
#                             ends, and the cases of the 24 parts with two seeds, each with the Rust's answer in it (mac/differential)
#   arm64.sh run <folder>     on arm64: links mac/blood-ffi/test.c with each library and runs every part, seed and back end, four at a time
# A run is good only if the program ended with 0, its last line says 0 traps and 0 wrong, and it had cases; the two back ends must have had
# the same number of cases for each part and seed. The Rust itself runs on x86-64 only, as reports/fork/move-0.0.27/core has it.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); how=${1:?make or run}; mkdir -p "${2:?the folder}"; d=$(cd "$2" && pwd)
parts() { (cd "$root/mac/blood-ffi/broken" && ls ./*.txt | sed 's/.*\///; s/\.txt$//' | grep -v '^threads$'); }
case $how in
make)
    lib() { # own | clang
        x=; [ "$1" = own ] || x=--clang
        # shellcheck disable=SC2086
        env -u BLOOD_CC -u BLOOD_RELEASE_CC -u BLOOD_LIBLLVM -u BLOOD_DB VB_BLOOD=0.0.27 BLOOD_JOBS=2 BLOOD_CACHE_DIR="$d/cache-$1" "$root/mac/blood-ffi/build.sh" \
            --target aarch64-unknown-linux-gnu $x --with "$root/mac/blood-ffi/for-tests/list_hold" --with "$root/mac/blood-ffi/for-tests/shared_state" \
            -o "$d/build-$1" > "$d/$1.log" 2>&1 || { tail -20 "$d/$1.log" >&2; echo "arm64: the library ($1) does not build" >&2; return 1; }
        mkdir -p "$d/$1"; cp "$d/build-$1"/{libvulti_blood.a,vb_mac.h,dispatch.h,vulti_blood_raw.h} "$d/$1/"; rm -rf "$d/build-$1" "$d/cache-$1"
    }
    lib own & a=$!; lib clang & b=$!; wait $a; wait $b
    ! cmp -s "$d/own/libvulti_blood.a" "$d/clang/libvulti_blood.a" || { echo "arm64: the two back ends gave one file" >&2; exit 1; }
    . "$root/scripts/reference.sh"
    (cd "$root/mac/differential" && reference_for_cargo && CARGO_TARGET_DIR="$d/cargo" cargo build --release --locked)
    mkdir -p "$d/cases"; export d
    for p in $(parts); do echo "$p 1"; echo "$p 2"; done | xargs -P4 -L1 bash -c 'set -euo pipefail; "$d/cargo/release/vb-mac-cases" "$2" 1 "$1" | gzip -3 > "$d/cases/$1-$2.gz"' _
    rm -rf "$d/cargo" "$d"/*.log; git -C "$root" rev-parse HEAD > "$d/commit"
    echo "arm64: made: 2 libraries, $(ls "$d/cases" | wc -l) case files, $(du -sm "$d" | cut -f1) MB" ;;
run)
    [ "$(uname -m)" = aarch64 ] || { echo "arm64: this is $(uname -m)" >&2; exit 2; }
    for b in own clang; do cc -O2 -Wall -Wextra -I"$d/$b" "$root/mac/blood-ffi/test.c" "$d/$b/libvulti_blood.a" -o "$d/$b/test" -lm -lpthread -ldl; done
    rm -rf "$d/out"; mkdir "$d/out"; export d
    # The program's own verdict: the one line that begins "N cases,". It prints the depth of its stack after it. None, or two: no verdict.
    verdict() { [ "$(grep -cE '^[0-9]+ cases, ' "$1")" = 1 ] && grep -E '^[0-9]+ cases, ' "$1" || echo "no verdict: $(tail -1 "$1")"; }
    one() { # part seed back-end
        f=$d/out/$1-$2-$3 t=$(date +%s) rc=0
        gzip -dc "$d/cases/$1-$2.gz" | timeout 3600 "$d/$3/test" > "$f" 2>&1 || rc=$?
        l=$(verdict "$f")
        if [ $rc = 0 ] && echo "$l" | grep -qE '^[1-9][0-9]* cases, [0-9]+ damaged arguments, 0 traps, 0 wrong$'; then v=ok; else v=FAILED; fi
        echo "$v $1 seed $2 $3: exit $rc: $l ($(( $(date +%s) - t )) s)" | tee "$f.said"
    }
    export -f one verdict
    want=0; list=; for p in $(parts); do for s in 1 2; do for b in own clang; do want=$((want + 1)); list="$list$p $s $b
"; done; done; done
    printf %s "$list" | xargs -P4 -L1 bash -c 'one "$@"' _ || :
    bad=$(cat "$d"/out/*.said | grep -cv '^ok ' || :); have=$(cat "$d"/out/*.said | wc -l)
    for p in $(parts); do for s in 1 2; do
        [ "$(verdict "$d/out/$p-$s-own" | cut -d' ' -f1)" = "$(verdict "$d/out/$p-$s-clang" | cut -d' ' -f1)" ] || { echo "FAILED $p seed $s: the back ends had other numbers of cases"; bad=$((bad + 1)); }
    done; done
    all=$(cat "$d"/out/*.said | sed -n 's/.*exit [0-9]*: \([0-9]*\) cases.*/\1/p' | awk '{ n += $1 } END { print n + 0 }')
    [ "$bad" = 0 ] && [ "$have" = "$want" ] && word=green || word=FAILED
    last="arm64: $word: $all cases in $have of $want runs, $bad bad; library of $(cat "$d/commit"), $(uname -sm)"
    [ -z "${GITHUB_STEP_SUMMARY:-}" ] || { echo "### $last"; echo; echo '```'; grep -hv '^ok ' "$d"/out/*.said || :; echo '```'; } >> "$GITHUB_STEP_SUMMARY"
    echo "$last"; [ $word = green ] ;;
*) echo "arm64: make or run" >&2; exit 2 ;;
esac
