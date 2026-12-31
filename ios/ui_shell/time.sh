#!/bin/sh
# time.sh DEVICE APP NEW_FOLDER [ROUNDS, 5]      the iPhone app's speed table, by scripts/time.txt, in the simulator DEVICE of your own with build.sh's sim APP.
# Milliseconds from the press to the row's end being there, looked for at each picture of the screen; and the longest time in which no picture came. Each round is
# a fresh install with a TEST vault of its own and 1,000 made-up logins (LOGINS=N for others). Nothing else running, please.
#   time.sh --linux ASSEMBLED NEW_FOLDER [ROUNDS]     the same script on any computer, without a screen (check/walk.sh): the app's own work alone.
# A simulator has the Mac's processor and disk: it says which row is slow against another, NOT what a phone takes. It cannot run on a phone yet: a test build there
# would go over the installed app (check-device.sh); that wants an app id and a profile of a trial's own. The released app has no such script and is not in it.
set -eu
here=$(cd "$(dirname "$0")" && pwd); n=${LOGINS:-1000}
csv() { python3 -c "import sys; print('name,url,username,password'); [print(f'site{i},https://site{i}.example/,ada{i},Made-up-{i}!x') for i in range($n)]"; }
script() { python3 - "$here/scripts/time.txt" "$n" <<'P'
import sys
t = open(sys.argv[1]).read(); n = int(sys.argv[2])
if n < 776: sys.exit("time: LOGINS is 776 at least, for the script looks for site770 to 775")
print(t.replace("1,001", f"{n + 1:,}").replace("1,000", f"{n:,}").replace("Imported 1000 logins", f"Imported {n} logins"), end="")
P
}
if [ "${1:-}" = --linux ]; then
    from=$2; mkdir "$3"; o=$(cd "$3" && pwd); rounds=${4:-5}; script > "$o/time.txt"
    # walk.sh makes its folder itself: the CSV is laid in it between the two scripts by a third that waits.
    i=0; while [ $i -lt "$rounds" ]; do i=$((i + 1)); echo "round $i of $rounds" >&2
        ( while [ ! -d "$o/$i/main" ]; do sleep 1; done; mkdir -p "$o/$i/open/csv"; csv > "$o/$i/open/csv/many.csv" ) & w=$!
        sh "$here/check/walk.sh" "$from" "$o/$i" "$here/scripts/first.txt" "$o/time.txt" > "$o/$i.log" 2>&1 || { kill $w 2> /dev/null; tail -20 "$o/$i.log" >&2; exit 1; }; wait $w
    done; where="$(uname -sm), no screen"
else
    dev=$1 app=$2; mkdir "$3"; o=$(cd "$3" && pwd); rounds=${4:-5}; script > "$o/time.txt"
    id=$(plutil -extract CFBundleIdentifier raw -o - "$app/Info.plist")
    i=0; while [ $i -lt "$rounds" ]; do i=$((i + 1)); echo "round $i of $rounds" >&2
        FRESH=1 TIME=240 "$here/run.sh" "$dev" "$app" "$o/$i-first" "$here/scripts/first.txt" > "$o/$i-first.log"
        grep -q '^drive: until Unlock: done' "$o/$i-first.log" || { echo "time: first.txt did not end: $o/$i-first.log" >&2; exit 1; }
        home="$(xcrun simctl get_app_container "$dev" "$id" data)/Library/Application Support/Vulti Blood Screens/test"
        [ -d "$home/main" ] || { echo "time: no vault in $home" >&2; exit 1; }
        mkdir -p "$home/open/csv"; csv > "$home/open/csv/many.csv"
        # A `shot` makes run.sh wait for the script's end, and take no picture meanwhile.
        { cat "$o/time.txt"; echo "shot end"; } > "$o/$i.txt"
        TIME=300 "$here/run.sh" "$dev" "$app" "$o/$i-time" "$o/$i.txt" > "$o/$i.log"
    done; where="$(sw_vers -productVersion 2> /dev/null), $(sysctl -n machdep.cpu.brand_string 2> /dev/null), simulator $dev"
fi
python3 - "$o" "$rounds" "$where" <<'P'
import re, statistics, sys
from pathlib import Path
o, n, where = Path(sys.argv[1]), int(sys.argv[2]), sys.argv[3]; rows, bad = {}, 0
for i in range(1, n + 1):
    t = (o / f"{i}.log").read_text(errors="replace")
    for name, a, b in re.findall(r"drive: time (.*): ([0-9.]+), stood still ([0-9.]+)", t): rows.setdefault(name, []).append((float(a), float(b)))
    for l in re.findall(r"(?:drive|walk): .*NO.*", t): bad += 1; print(f"round {i}: {l}")
want = [re.sub(r" / .*", "", l[5:]) for l in (o / "time.txt").read_text().splitlines() if l.startswith("time ")]
print(f"\n{where}; {n} rounds\n\n| | median, ms | worst | stood still at most | rounds |\n|---|---|---|---|---|")
for w in want:
    v = rows.get(w, []); bad += len(v) != n
    print(f"| {w} | {statistics.median(x[0] for x in v):,.0f} | {max(x[0] for x in v):,.0f} | {max(x[1] for x in v):,.0f} | {len(v)} |" if v else f"| {w} | NOT THERE | | | 0 |")
sys.exit(1 if bad else 0)
P
