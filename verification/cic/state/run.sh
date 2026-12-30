#!/bin/sh
# Usage: run.sh /absolute/prover-root /absolute/vulti-root [--replay|--record]
set -eu
here=$(cd "$(dirname "$0")" && pwd)
dir=$(cd "$1" && pwd)
root=$(cd "$2" && pwd)
mode=${3:---check}
case "$mode" in --check|--record|--replay) ;; *) exit 2;; esac
export BLOOD_STD_STORE=0
ulimit -s 65520
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
evidence=$here/evidence
run() (
    group=$1
    shift
    mkdir -p "$scratch/$group/pkg"
    cd "$scratch/$group"
    if [ "$mode" = --replay ]; then
        bundle="$evidence/$group.bproof"
    else
        bundle="$group.bproof"
        cp -R "$dir/std" .
        cp -R "$dir/pkg/verify" pkg/
        echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' > workspace.blood
        python3 "$here/stage.py" "$root" "$PWD" "$group"
        flag=--check-lock
        lock="$evidence/$group.spec.lock"
        if [ "$mode" = --record ]; then flag=--write-lock; lock="$group.spec.lock"; fi
        "$dir/prover" prove --cic apps/vproof/specs --prelude "$dir/tools/verify/kernel-lean/reflect.bproof" \
            "$flag" "$lock" --bproof "$bundle" >"$group.log" 2>&1 || { cat "$group.log"; exit 1; }
        cat "$group.log"
        grep -q '^BOUNDARY ok=true' "$group.log"
        [ "$(grep -c '^PROVED ' "$group.log")" -eq "$#" ]
        if grep -q 'goals=0/\|paths=0 ' "$group.log"; then exit 1; fi
    fi
    count=$#
    while [ "$count" -gt 0 ]; do
        name=$1
        shift
        set -- "$@" --headline "Contracts.vproof.$name.verified:Proofs.vproof.$name.verified"
        count=$((count - 1))
    done
    "$dir/recheck" --spec-prefix Specs --contract-prefix Contracts "$@" "$bundle" >"$group.recheck" 2>&1 || { cat "$group.recheck"; exit 1; }
    cat "$group.recheck"
    if [ "$mode" = --record ]; then
        cp "$group.bproof" "$group.log" "$group.spec.lock" "$group.recheck" "$evidence/"
    fi
)
run backup lengths
run policy inked is_control is_cosigner later
run wide is_cosigner valid_id
run projected is_live Open.there opened Soft.may
run keytags Error.tag
