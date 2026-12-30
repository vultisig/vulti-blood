#!/bin/bash
# The full differential runs of the reports, in slices over the cores.
#   run-full.sh <output folder> [seed] [percent] [jobs]
# Build first: harness/shares/build-blood.sh. A slice that fails keeps its
# output; tools/sum.py adds the slices up.
set -eu
cd "$(dirname "$0")"
out=$(mkdir -p "$1" && cd "$1" && pwd); seed=${2:-}; percent=${3:-100}; jobs=${4:-4}
: "${CARGO_TARGET_DIR:=$(cd ../.. && pwd)/target/m-shares}"; export CARGO_TARGET_DIR
cargo test --offline --locked --release --no-run > "$out/build.log" 2>&1
bin() { sed -n "s|^  Executable tests/$1.rs (\(.*\))\$|\1|p" "$out/build.log"; }
export VSH_PERCENT=$percent out; [ -z "$seed" ] || export VSH_SEED=$seed
{
    for f in group rng; do for t in $("$(bin $f)" --list | sed -n 's/: test$//p'); do echo "$(bin $f) $t 0/1 $f"; done; done
    for t in $("$(bin sharing)" --list | sed -n 's/: test$//p'); do
        case $t in dkg_*|reshare_*) n=8;; tampered_*) n=4;; json_p*|json_ed) n=2;; *) n=1;; esac
        for k in $(seq 0 $((n - 1))); do echo "$(bin sharing) $t $k/$n sharing"; done
    done
} | xargs -P "$jobs" -L 1 bash -c 'n="$3-$1-${2%/*}"; VSH_SPLIT=$2 "$0" "$1" --exact --nocapture > "$out/$n.txt" 2>&1 || echo "FAILED $n" >> "$out/failed"'
python3 -I tools/sum.py "$out"
