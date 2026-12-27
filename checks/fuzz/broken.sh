#!/bin/bash
# Shows that the fuzzer can fail: each line of broken.txt is put into a copy of Blood's library, and its target must stop.
#   broken.sh SEEDS [seconds]     SEEDS: a corpus as seeds.py writes it. Prints when each was found: among the seeds, or after how many inputs.
set -u
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); seeds=$(cd "$1" && pwd); secs=${2:-60}; n=0 missed=0
export BLOOD_CACHE_DIR=${BLOOD_CACHE_DIR:-$root/target/fuzz/blood-cache}
while IFS= read -r line; do case $line in \#*|"") continue ;; esac
    t=${line%%|*}; rest=${line#*|}; file=${rest%%|*}; edit=${rest#*|}; n=$((n + 1)); o=$root/target/fuzz/broken$n; rm -rf "${o:?}"; mkdir -p "$o/c"
    FZ_OUT=$o FZ_EDIT=$edit FZ_FILE=$file "$here/build.sh" > "$o/said" 2>&1 || { echo "NOT BUILT $n $t $file: $(tail -1 "$o/said")"; missed=$((missed + 1)); continue; }
    dict=; [ ! -f "$here/dict/$t" ] || dict=-dict=$here/dict/$t
    from=$(date +%s); FZ=$t "$o/core" $dict -max_total_time="$secs" -max_len=20000 -artifact_prefix="$o/" "$o/c" "$seeds/$t" > "$o/log" 2>&1; rc=$?
    at=$(grep -aoE '^#[0-9]+' "$o/log" | tail -1)
    if [ $rc = 0 ]; then echo "MISSED $n $t $file (${secs}s, $at inputs)"; missed=$((missed + 1)); else
        grep -aq INITED "$o/log" && when="after ${at#\#} inputs, $(($(date +%s) - from)) s" || when="among the seeds"
        echo "caught $n $t $file $when: $(grep -a FINDING "$o/log" | head -1 | cut -d: -f3-)"; fi
    rm -rf "${o:?}"
done < "$here/broken.txt"
echo "$((n - missed)) of $n caught"; [ $missed = 0 ]
