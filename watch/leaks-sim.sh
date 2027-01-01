#!/bin/sh
# ON A MAC, NEVER RUN YET: what the watch app in a simulator holds in memory, in its files and in the log, of what a watch never gets.
#
#   watch/leaks-sim.sh <UDID of the watch simulator> <file: a known secret of the TEST vault on each line>
#
# The file: the whole secret of a one-time code, a password, the vault's name, the code's passphrase, as they were typed into the test vault on the phone's
# simulator. The watch gets a PIECE of a one-time code's secret and a share of the key, so none of the lines may be found, in UTF-8, UTF-16, base64 or
# hex. Run it with VultiWatch in front, after it has joined, helped at an unlock and given a code. A test vault alone. Only counts are printed; the memory's
# file is wiped at the end. With `WATCH_LEAKS_MUST_SEE=Vulti` it looks for that word too, which IS there: 0 of it means that nothing was looked at.
set -eu
device=$1 known=$2 id=${ID:-org.vulti.blood.watch}
[ -s "$known" ] || { echo "leaks-sim: no known secrets in $known" >&2; exit 2; }
w=$(mktemp -d); trap 'rm -Pf "${w:?}"/* 2>/dev/null || true; rmdir "${w:?}"' EXIT
data=$(xcrun simctl get_app_container "$device" "$id" data)
pid=$(xcrun simctl spawn "$device" launchctl list | awk -v i="$id" 'index($3, "UIKitApplication:" i) == 1 { print $1 }')
case $pid in ''|-|*[!0-9]*) echo "leaks-sim: $id is not running in $device" >&2; exit 2;; esac
xcrun lldb -b -p "$pid" -o "process save-core --style full $w/memory" -o detach > "$w/lldb" 2>&1 || { tail -5 "$w/lldb"; exit 2; }
xcrun simctl spawn "$device" log show --last 1h --info --debug --predicate 'process == "VultiWatch"' > "$w/log"
python3 - "$known" "$w" "$data" "${WATCH_LEAKS_MUST_SEE:-Vulti}" <<'P'
import base64, mmap, os, re, sys
from pathlib import Path
known, w, data, must = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3]), sys.argv[4]
def forms(t):
    b = t.encode(); out = {b, t.encode("utf-16-le"), b.hex().encode(), b.hex().upper().encode()}
    for s in range(3):
        p = b[s:]; p = p[:len(p) // 3 * 3]
        if len(p) >= 9: out.add(base64.b64encode(p))
    return out
def count(path, all_):
    if not path.stat().st_size: return 0
    with open(path, "rb") as f, mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ) as m: return sum(len(re.findall(re.escape(x), m)) for x in all_)
lines = [l for l in known.read_text().splitlines() if l.strip()]
if any(len(l) < 6 for l in lines): sys.exit("leaks-sim: a known secret under 6 characters would be found by chance")
files = [p for p in data.rglob("*") if p.is_file() and not p.is_symlink()]
bad = 0
for n, l in enumerate(lines, 1):
    f = forms(l); m, d, g = count(w / "memory", f), sum(count(p, f) for p in files), count(w / "log", f); bad += m + d + g > 0
    print(f"known secret {n}: memory {m}, its files {d}, the log {g}")
seen = count(w / "memory", forms(must)); print(f"'{must}' in memory: {seen}; {(w / 'memory').stat().st_size >> 20} MB of memory, {len(files)} files, {sum(1 for _ in open(w / 'log', errors='replace'))} lines of log")
print("its files: " + ", ".join(sorted(str(p.relative_to(data)) for p in files)))
if not seen: bad += 1; print("leaks-sim: the memory was not looked at")
print(f"leaks-sim: {bad} wrong"); sys.exit(bad > 0)
P
