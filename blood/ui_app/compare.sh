#!/bin/sh
# Our side of decision 45: the steps that reports/handoff/mac/baseline-times.md timed in the Swift app, on this app, with the same made-up logins.
#   compare.sh <vulti-ui, a RELEASE build> <new folder> [runs, 5] [sizes, "1000 10000"]
# Then the table:   python3 reports/handoff/mac/baseline-time/summary.py <new folder>/results.tsv
# What it times: the app's own work, its layout and drawing lists too, up to where a window would take them. NOT in it: a window, the graphics card,
# the keychain, Touch ID. The other device answers over a folder, looked at each 5 ms. "drawn" is the first drawing after the step, "settled" is when
# nothing of it is left to do, on any thread: the jobs run on two threads beside this one, as in the app. "window" is when the window's own thread
# was last at one piece of work for 8 ms or more, which is what "settled" says of the Swift app; "longest" is the longest such piece. With INLINE=1
# every job runs on the one thread, one after another, as it was measured until 2026-12-27, and there are neither of the two. Each run is a new program on fresh copies of the vaults. Vaults and keys of its own alone; nothing of a person's is read.
set -eu
app=$(cd "$(dirname "$1")" && pwd)/$(basename "$1"); S=$(cd "$(dirname "$0")" && pwd)/scripts/compare
[ -n "${INLINE:-}" ] || export VULTI_THREADS=1
runs=${3:-5}; sizes=${4:-1000 10000}
mkdir "$2"; cd "$2"; out=$PWD/results.tsv; : > "$out"
load() { uptime | sed 's/.*average[s]*: *//; s/[ ,].*//'; }
# macOS has no `timeout`: the same by an alarm, which an exec keeps.
walk() { d=$1; who=$2; script=$3; shift 3; VULTI_TIMES=1 VULTI_XFER=$PWD/$d/x VULTI_LINK=$PWD/$d/link VULTI_NAME=$who perl -e 'alarm shift; exec @ARGV or die' 600 "$app" walk "$PWD/$d/$who" "$script" "$@"; }
for n in $sizes; do
    v=vault-$n; mkdir -p "$v/x" "$v/link" "$v/A" "$v/B"
    for f in "$S"/*.txt; do sed "s/COUNT/$n/g; s/MORE/$((n + 1))/g" "$f" > "$v/$(basename "$f")"; done
    walk "$v" A "$PWD/$v/makeA.txt" > "$v/makeA.log" 2>&1 & a=$!; walk "$v" B "$PWD/$v/makeB.txt" > "$v/makeB.log" 2>&1 & b=$!
    wait $a || true; wait $b || true
    if grep -H '^FAIL' "$v"/make?.log || ! grep -q '^ok   benchlogins' "$v/makeA.log"; then echo "compare: the vault of $n was not made" >&2; exit 1; fi
    r=1; while [ $r -le "$runs" ]; do
        d=run-$n-$r; mkdir "$d" "$d/x" "$d/link"; cp -R "$v/A" "$v/B" "$d/"; l=$(load)
        walk "$d" B "$PWD/$v/B.txt" > "$d/B.log" 2>&1 & b=$!
        began=$(perl -MTime::HiRes=time -e 'printf "%d", time * 1000000')
        walk "$d" A "$PWD/$v/A.txt" > "$d/A.log" 2>&1 || true
        wait $b || true
        if grep -H '^FAIL' "$d"/*.log; then echo "compare: run $r at $n failed" >&2; exit 1; fi
        answered=$(awk -F'\t' '$1 == "time" && $2 == "answered" { print $5 }' "$d/B.log")
        awk -F'\t' -v r=$r -v l="$l" -v n="$n" -v began="$began" -v answered="$answered" '
            function say(name, us) { printf "blood\t%s\t%s\t%s\t%s\t%.3f\n", r, l, n, name, us / 1000 }
            $1 != "time" { next }
            $2 == "launched" { say("launch: home screen ready, no window", $5 - began); next }
            $2 ~ /^unlock 2/ { two = $5 + $3 - answered; say($2 ", drawn", two); say("unlock 1+2", one + two); say($2 ", settled", $6 - answered); next }
            { say($2 ", drawn", $3); say($2 ", settled", $4) }
            NF > 6 { say($2 ", window", $7); say($2 ", longest", $8) }
            $2 ~ /^unlock 1/ { one = $4 }' "$d/A.log" >> "$out"
        rm -rf "$d/A" "$d/B" "$d/link" "$d/x"
        r=$((r + 1))
    done
    rm -rf "$v/A" "$v/B" "$v/link" "$v/x"
done
echo "$out"
