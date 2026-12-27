#!/bin/sh
# Medians of 15 runs, the three taken in turn: the translators' file against words.pack (packed and stored). After run.sh, over its folder:  bench.sh <that folder> <clone of vultisig/vulti>
set -eu
here=$(cd "$(dirname "$0")" && pwd); to=$(cd "$1" && pwd); words=$(cd "$2/i18n/words" && pwd)
cp "$here/bench.blood" "$to/ws/app/i18n_bench.blood"
(cd "$to/ws" && BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 blood build app.i18nbench.main --release -o "$to/bench" > "$to/bench.said" 2>&1) || { tail -20 "$to/bench.said"; exit 1; }
printf '%-8s %-7s %8s %8s %10s\n' language from load_us mem_kB t_call_ns
for l in de es fr it ja ko nl pl pt-BR zh-Hans en; do
    rm -f "$to"/runs.*
    for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
        for f in "json $words/$l.json" "pack $to/words.pack" "stored $to/fix/stored.pack"; do set -- $f; "$to/bench" "$l" "$2" >> "$to/runs.$1"; done
    done
    for f in json pack stored; do
        med() { cut -d' ' -f$1 "$to/runs.$f" | sort -n | sed -n 8p; }
        printf '%-8s %-7s %8s %8s %10s\n' "$l" "$f" "$(med 1)" "$(med 2)" "$(med 3)"
    done
done
