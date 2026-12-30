#!/bin/bash
# Keeps a run's corpus small enough for the repository: for each target the fewest inputs that reach all it reached.
#   FZ_KEEP=<another folder> keep.sh WORK [cores]     ONLY="sync browser" for some targets alone.     -> checks/fuzz/corpus/<target>.tar.xz;  unpack all into a WORK/corpus:  for f in checks/fuzz/corpus/*.xz; do tar -xJf $f -C WORK/corpus; done
# Inputs over 16 KB stay out; every key and text in them is made up (seeds.py, FZ_SEEDS, the fuzzer).
set -eu
here=$(cd "$(dirname "$0")" && pwd); export W=$(cd "$1" && pwd) K=${FZ_KEEP:-$here/corpus}; jobs=${2:-3}; mkdir -p "$K"
one() {
    t=$2; m=$W/kept/$t; rm -rf "${m:?}" "$m.from"; mkdir -p "$m"
    cp -r "$W/corpus/$t" "$m.from" 2>/dev/null || true   # a run that goes on takes files away
    FZ=$t timeout ${FZ_LIMIT:-3000} "$1" -merge=1 -max_len=16000 -rss_limit_mb=4000 "$m" "$m.from" > "$W/kept/$t.log" 2>&1 || { echo "$t: the merge failed: $(tail -1 "$W/kept/$t.log")"; return; }
    rm -rf "$m.from"; [ -n "$(ls "$m")" ] || return 0
    tar -C "$W/kept" --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner -cf - "$t" | xz -9 > "$K/$t.tar.xz"
    echo "$t: $(ls "$W/corpus/$t" | wc -l) -> $(ls "$m" | wc -l), $(stat -c %s "$K/$t.tar.xz") bytes"
}; export -f one
for p in core net help app pkg img; do r=$here/../../target/fuzz/$p; [ -x "$r" ] || continue; FZ= "$r" 2>&1 | sed -n "s|^  \(.*\)|\1|p" | while read -r t; do [ -z "${ONLY:-}" ] || case " $ONLY " in *" $t "*) ;; *) continue ;; esac; echo "$r $t"; done; done | xargs -P"$jobs" -L1 bash -c 'one "$0" "$1"'
du -sh "$K"
