#!/bin/sh
# The slow tests, which push.sh does not run: those that hide a key in a picture, or hold values at the edge of what fits. Whoever has pushed under
# blood/ runs it on what is on main then, and says what it said (CONTRIBUTING.md). About four minutes on 4 idle cores.
#   slow.sh <a workspace of its own; it is made anew>        VB_MADE=1: it is there already, and tested as it is
# All of them in one release program, 4 side by side at most; one that failed runs once more, alone, since beside others on a busy machine it may
# only have run over its time. A line for each: ok, ok alone, FAILED. Exit 1 with one that failed, 2 when they could not be run.
set -u
here=$(cd "$(dirname "$0")" && pwd); ws=${1:?the workspace}
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
if [ -z "${VB_MADE:-}" ]; then
    echo "slow: at $(git -C "$here" rev-parse --short HEAD)$([ -z "$(git -C "$here" status --porcelain --untracked-files=no)" ] || echo ', with changes that are not committed')"
    rm -rf "$ws"; sh "$here/workspace.sh" "$ws" > /dev/null || exit 2
fi
cd "$ws" || exit 2
four=; [ "$(getconf _NPROCESSORS_ONLN)" -gt 4 ] && command -v taskset > /dev/null && four='taskset -c 0-3'
exec python3 - "$four" <<'P'
import json, pathlib, re, subprocess, sys
four = sys.argv[1].split()
def run(*what):
    r = subprocess.run([*four, "blood", "test", *what, "--release", "--format=json"], stdin=subprocess.DEVNULL, capture_output=True, text=True)
    for l in r.stdout.splitlines():
        if l.startswith('{"route"'): return json.loads(l)
    sys.exit(print("slow: they could not be run\n" + (r.stdout + r.stderr)[-3000:]) or 2)
def good(c): return not c["refusal"] and c["observation"]["stop"] == "Complete" and not c["observation"]["detail"]
all = run("app", "--tag", "slow")
# One that a slip in its tag left out would be missed by nobody.
want = sum(len(re.findall(r'^@tag\("slow"\)', f.read_text(), re.M)) for f in pathlib.Path("app").rglob("*.blood"))
bad = 0
for c in all["choices"]:
    said = "ok"
    if not good(c):
        again = run(c["name"])
        said = "ok alone" if again["ok"] and again["picked"] == 1 else "FAILED"
    print(f"{said:9} {c['name']}", flush=True)
    if said == "FAILED":
        bad += 1
        o = again["choices"][0]
        print("          " + (o["refusal"] or o["observation"]["detail"] or o["observation"]["stop"]).splitlines()[0][:400], flush=True)
print(f"slow: {len(all['choices'])} tests, {bad} failed")
if len(all["choices"]) != want or not want: sys.exit(print(f"slow: {want} tests have the tag") or 2)
sys.exit(1 if bad else 0)
P
