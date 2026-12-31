#!/bin/sh
# What of Blood's runtime and of the C library the watch's core uses while a phone and a watch talk once: callgrind sees each function that ran.
#
#   checks/watch/reach.sh [folder with libwatch_core.so of run.sh]       after STEP=good checks/watch/run.sh; needs valgrind
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd); lib=${1:-$root/target/watch-check/clang}; out=$root/target/watch-reach.out
LD_LIBRARY_PATH="$lib" valgrind --tool=callgrind --callgrind-out-file="$out" "$root/target/watch-talk/release/watch-talk" talk 1 > "$out.said" 2>&1
python3 - "$out" <<'P'
import re, sys
names, ran, c, ob, fn, cob, cfn = {}, set(), set(), "", "", "", ""
def name(s, kind):
    m = re.match(r"\((\d+)\)(?: (.*))?", s)
    if m[2]: names[kind, m[1]] = m[2]
    return names.get((kind, m[1]), "?")
for l in open(sys.argv[1]):
    k, _, v = l.rstrip().partition("=")
    if k == "ob": ob = name(v, "o")
    elif k == "fn": fn = name(v, "f"); cob = ""; "watch_core" in ob and ran.add(fn)
    elif k == "cob": cob = name(v, "o")
    elif k == "cfn": cfn = name(v, "f")
    elif k == "calls":
        if "watch_core" in ob and cob and "watch_core" not in cob: c.add(re.sub(r"@.*", "", cfn))
        cob = ""
rt = sorted({re.sub(r"_[0-9a-f]{20,}$", "", m[0]) for f in ran if (m := re.search(r"std\.(rt|sync|hot|tasks|sys|os)\.[\w.]+", f))})
print(f"{len(ran)} functions of the library ran, {len(rt)} of them the runtime's:"); print(" ", " ".join(rt)); print("the C library's:"); print(" ", " ".join(sorted(c)))
never = [w for w in ("std.tasks", "std.rt.pool_worker", "std.rt.cont", "pthread_create", "clone") if any(w in x for x in ran | c)]
print("threads, tasks:", never or "none")
P
