#!/bin/bash
# Shows that the fuzzer can fail: each line of broken.txt is put into a copy of Blood's library, and its target must stop.
#   broken.sh core|net|app|pkg SEEDS [seconds]     ONLY="3 4" for some lines alone. SEEDS: a corpus as seeds.py writes it. Prints when each was found: among the seeds, or after how many inputs.
# net, pkg: Blood 0.0.23 on the path. The lines are in <program>/broken.txt, the core's beside this file. A target `twin:name` is asked beside the original in Go, and wants FZ_TWIN (net/build.sh).
set -u
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); p=$1 seeds=$(cd "$2" && pwd); secs=${3:-60}; n=0 tried=0 good=0; at=$here; [ "$p" = core ] || at=$here/$p
[ "$p" != core ] || export BLOOD_CACHE_DIR=${BLOOD_CACHE_DIR:-$root/target/fuzz/blood-cache}
while IFS= read -r line; do case $line in \#*|"") continue ;; esac
    t=${line%%|*}; rest=${line#*|}; file=${rest%%|*}; edit=${rest#*|}; n=$((n + 1)); [ -z "${ONLY:-}" ] || case " $ONLY " in *" $n "*) ;; *) continue ;; esac; tried=$((tried + 1)); o=$root/target/fuzz/broken-$p$n; rm -rf "${o:?}"; mkdir -p "$o/c"
    FZ_OUT=$o FZ_EDIT=$edit FZ_FILE=$file "$at/build.sh" > "$o/said" 2>&1 || { echo "NOT BUILT $n $t $file: $(tail -1 "$o/said")"; continue; }
    dict=; [ ! -f "$here/dict/$t" ] || dict=-dict=$here/dict/$t
    q=$p; case $t in twin:*) q=twin t=${t#twin:} ;; esac
    from=$(date +%s); FZ=$t "$o/$q" $dict -max_total_time="$secs" -max_len=20000 -timeout=20 -artifact_prefix="$o/" "$o/c" "$seeds/$t" > "$o/log" 2>&1; rc=$?
    ran=$(grep -aoE '^#[0-9]+' "$o/log" | tail -1)
    if [ $rc = 0 ]; then echo "MISSED $n $t $file (${secs}s, $ran inputs)"
    elif ! grep -aqE 'FINDING|ERROR: (libFuzzer|AddressSanitizer)' "$o/log"; then echo "NO RESULT $n $t: $(tail -1 "$o/log")"
    else
        grep -aq INITED "$o/log" && when="after ${ran#\#} inputs, $(($(date +%s) - from)) s" || when="among the seeds"
        echo "caught $n $t $file $when: $(grep -aE 'FINDING|ERROR:' "$o/log" | head -1 | cut -d: -f2- | cut -c1-90)"; good=$((good + 1)); fi
    rm -rf "${o:?}"
done < <(cat "$at/broken.txt")
echo "$good of $tried caught"; [ $good = $tried ]
