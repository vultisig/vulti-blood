#!/bin/sh
# green.sh <run id of gate.yml> [job name ...]      was every part of that run green, and on which commit? For release/green.
# Reads the run's jobs with gh. The parts wanted are named here, not read from the run: a part that did not run, was skipped or cancelled is
# missing, and missing is not green. With names given, only those are asked (for a run by hand of one part).
# Prints one line for each part and ends "green: all N parts on <commit>" (exit 0), or names what is not (exit 1).
set -eu
run=${1:?the run id}; shift
[ $# -gt 0 ] || set -- "fast (1)" "fast (2)" "fast (3)" "slow (tests)" "slow (devices)" "slow (busy)" "slow (gate)" "slow (walk)" "slow (asks)" "slow (iphone)" "slow (core)" "slow (vectors)" "slow (notices)" \
    "others (1)" "others (2)" "others (3)" "others (4)" "others (5)" "others (6)" "others (7)"
sha=$(gh api "repos/vultisig/vulti-blood/actions/runs/$run" --jq '.head_sha')
jobs=$(gh api "repos/vultisig/vulti-blood/actions/runs/$run/jobs?per_page=100" --jq '.jobs[] | .name + "\t" + (.conclusion // .status)')
bad=0; n=0
for want in "$@"; do
    n=$((n + 1)); got=$(printf '%s\n' "$jobs" | awk -F'\t' -v w="$want" '$1 == w { print $2 }' | tail -1)
    echo "$want: ${got:-MISSING}"; [ "$got" = success ] || bad=$((bad + 1))
done
if [ $bad = 0 ]; then echo "green: all $n parts on $sha (run $run)"; else echo "NOT green: $bad of $n parts on $sha (run $run)"; exit 1; fi
