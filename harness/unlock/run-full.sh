#!/bin/bash
# The full differential runs of the reports, in slices over the cores.
#   run-full.sh <output folder> [seed] [percent] [jobs]
# Build first: harness/unlock/build-blood.sh. A slice that fails keeps its
# output; tools/sum.py adds the slices up.
set -eu
cd "$(dirname "$0")"
out=$(mkdir -p "$1" && cd "$1" && pwd); seed=${2:-}; percent=${3:-100}; jobs=${4:-4}
: "${CARGO_TARGET_DIR:=$(cd ../.. && pwd)/target/m-unlock}"; export CARGO_TARGET_DIR
cargo test --offline --locked --release --no-run > "$out/build.log" 2>&1
bin() { sed -n "s|^  Executable tests/$1.rs (\(.*\))\$|\1|p" "$out/build.log"; }
export VUN_PERCENT=$percent out; [ -z "$seed" ] || export VUN_SEED=$seed
{
    for t in $("$(bin unlock)" --list | sed -n 's/: test$//p'); do
        case $t in whole_*|tampered_*) n=8;; json*) n=2;; *) n=1;; esac
        for k in $(seq 0 $((n - 1))); do echo "$(bin unlock) $t $k/$n unlock"; done
    done
} | xargs -P "$jobs" -L 1 bash -c 'n="$3-$1-${2%/*}"; VUN_SPLIT=$2 "$0" "$1" --exact --nocapture > "$out/$n.txt" 2>&1 || echo "FAILED $n" >> "$out/failed"'
python3 -I tools/sum.py "$out"
