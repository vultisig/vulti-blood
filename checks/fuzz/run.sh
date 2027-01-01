#!/bin/bash
# Runs the targets in turn, each for a while, on some cores, until stopped or for a number of rounds.
#
#   run.sh WORK [-j cores] [-s seconds a turn] [-r rounds] [-b program ...] [target ...]
#
# WORK/corpus/<target>  grows and is kept; WORK/found/<target>/  an input that stopped it, with its log beside it;
# WORK/differences/<target>/  what `twin` read otherwise than the original, one input for each reason;
# WORK/turns.tsv        one row a turn: when, target, seconds, executions, edges, features, inputs in the corpus, and `found` if it stopped.
set -u
work=$(mkdir -p "$1" && cd "$1" && pwd); shift
here=$(cd "$(dirname "$0")" && pwd); progs=() jobs=3 secs=300 rounds=1000000
while getopts j:s:r:b: o; do case $o in j) jobs=$OPTARG ;; s) secs=$OPTARG ;; r) rounds=$OPTARG ;; b) progs+=("$OPTARG") ;; *) exit 2 ;; esac; done; shift $((OPTIND - 1))
[ ${#progs[@]} -gt 0 ] || progs=("$here"/../../target/fuzz/{core,net,help,app,pkg,img,twin})
turn() {
    prog=$1 name=$(basename "$1" .running) t=$2; d=$work/corpus/$t; f=$work/found/$t; mkdir -p "$d" "$f"; log=$work/$t.$name.log; from=$(date +%s)
    dict=; [ ! -f "$here/dict/$t" ] || dict=-dict=$here/dict/$t
    # Longer where each input costs a key or much lies behind it; short where a few bytes are all there is.
    # `zone` and `things` set the clock that libFuzzer looks at: its alarm must not ring.
    late=30; case $t in zone|things) late=0 ;; esac
    case $t in record|sync|handshake|dealing|backup|node|tls|mcp|unlock|quic|quicways|irohnode|irohpage|merging|mirroring) long=$((secs * 4)) ;; activitybox|hidden|backuphead) long=$((secs / 6 + 1)) ;; *) long=$secs ;; esac
    mkdir -p "$work/differences/$t"; FZ_COLLECT=$work/differences/$t FZ=$t timeout -k 5 $((long * 3 + 600)) "$prog" $dict -max_total_time=$long -timeout=$late -rss_limit_mb=2500 -max_len=${FZ_LEN:-20000} -use_value_profile=$((RANDOM % 2)) -print_final_stats=1 -artifact_prefix="$f/" "$d" > "$log" 2>&1
    rc=$?; end=$(date +%s); hit=; [ $rc = 0 ] || { hit=found; cp "$log" "$f/$(date +%m%d-%H%M%S).log"; }
    n=$(grep -a 'number_of_executed_units' "$log" | grep -oE '[0-9]+$'); last=$(grep -aE '^#[0-9]+.* cov: ' "$log" | tail -1)
    [ -n "$n" ] || n=$(echo "$last" | grep -oE '^#[0-9]+' | tr -d '#')
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(date -u +%FT%T)" "$name" "$t" $((end - from)) "${n:-0}" "$(echo "$last" | sed -n 's/.* cov: \([0-9]*\).*/\1/p')" "$(echo "$last" | sed -n 's/.* ft: \([0-9]*\).*/\1/p')" "$(ls "$d" | wc -l)" "$hit" >> "$work/turns.tsv"
}
for _ in $(seq "$rounds"); do for p in "${progs[@]}"; do
    [ -x "$p" ] || continue
    r=$work/$(basename "$p").running; cmp -s "$p" "$r" 2>/dev/null || { cp "$p" "$r.new" && mv "$r.new" "$r"; }   # a new build is taken at the next round
    all=("$@"); [ $# -gt 0 ] || all=($(FZ= "$r" 2>&1 | sed -n 's/^  //p'))
    for t in "${all[@]}"; do
        while [ "$(jobs -rp | wc -l)" -ge "$jobs" ]; do wait -n; done
        turn "$r" "$t" &
    done
done; done
wait
