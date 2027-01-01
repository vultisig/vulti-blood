#!/bin/sh
# The harnesses that are not in the root workspace (Cargo.toml, exclude), each with a workspace and a lock of its own: one command for all.
#   scripts/check-others.sh [--changed <base commit>] [name ...]        names as in harness-<name>; none: all of them
# A name may be a slice, name@k/n: the k-th of n parts of its long tests' cases (k from 0), where the harness knows VSH_SPLIT (checks/ci/others-shards.txt).
# For each: harness-<name>/build-blood.sh (its Blood library, and the check that its copies of other modules are still those), then
# cargo test --release --locked --no-fail-fast in it. One target folder for all (CARGO_TARGET_DIR, else target/others): 1.2 GB.
# All 24 one after another: 137 minutes on 4 cores (reports/speed-of-work); the slowest are shares 25, unlock 17, cosign 16 minutes.
# --changed <base>: only the harnesses the files changed since <base> can reach: its own folder, the module it builds, every module its
#   sync-*.sh copies from, a folder its Cargo.toml names by path. A change to this script, scripts/check-clones.py or vectors/: all.
#   It prints which and why, and the last line names those left out.
# Not here: harness-ct. It is no test harness: harness-ct/run.sh builds it for one port at a time and wants valgrind (reports/crypto).
# The compiler is release/pins', as for scripts/check.sh.
set -eu
cd "$(dirname "$0")/.."; root=$(pwd)
base=; [ "${1:-}" != --changed ] || { base=${2:?--changed <base commit>}; shift 2; }
. scripts/reference.sh
compiler_is_pinned others || exit 2; export VB_GATE=1; unset VB_BLOOD
unset BLOOD_SRC BLOOD_DB BLOOD_JOBS VSH_SPLIT
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$root/target/others}"
all=$(grep '^exclude' Cargo.toml | grep -oE 'harness-[a-z0-9_-]+' | sed 's/^harness-//' | grep -vx ct | tr '\n' ' ')
[ $# -gt 0 ] || set -- $all
left=
if [ -n "$base" ]; then
    said=$(python3 -I - "$base" "$@" <<'P'
import os, re, subprocess, sys
base, names = sys.argv[1], sys.argv[2:]
out = lambda *a: subprocess.run(a, check=True, capture_output=True, text=True).stdout
files = set(out("git", "diff", "--name-only", base).split("\n")) | set(out("git", "ls-files", "--others", "--exclude-standard").split("\n"))
files.discard("")
if any(f.startswith(("scripts/check-others.sh", "scripts/check-clones.py", "vectors/", "release/pins", "scripts/compiler.sh")) for f in files):
    print(" ".join(names)); print("  every harness: the change touches what all of them stand on", file=sys.stderr); sys.exit(0)
picked = []
for n in names:
    h = "harness-" + n; reads = {h + "/"}
    text = "".join(open(os.path.join(h, f), errors="replace").read() for f in os.listdir(h) if f.endswith(".sh"))
    reads |= {m + "/" for m in re.findall(r"blood/[a-z0-9_]+", text) if os.path.isdir(m)}
    reads |= {os.path.normpath(os.path.join(h, p)) + "/" for p in re.findall(r'path\s*=\s*"([^"]+)"', open(h + "/Cargo.toml").read())}
    why = sorted(f for f in files if f.startswith(tuple(reads)))
    if why: picked.append(n); print(f"  {n}: {why[0]}" + (f" and {len(why) - 1} more" if len(why) > 1 else ""), file=sys.stderr)
print(" ".join(picked))
P
    ) || { echo "others: what changed could not be read: all are run" >&2; said="$*"; }
    for n in "$@"; do case " $said " in *" $n "*) ;; *) left="$left $n" ;; esac; done
    # shellcheck disable=SC2086
    set -- $said
    [ $# -gt 0 ] || { echo "others: nothing of this change reaches a harness outside the root workspace; none run"; exit 0; }
fi
target_is_ours "$root" || exit 2
vectors/acvp/fetch.sh > /dev/null; vectors/wycheproof/fetch.sh > /dev/null
log=$(mktemp); trap 'rm -f "$log" "$log.rc"' EXIT
bad=; n=0; table="| harness | verdict | passed | failed | ignored | seconds |\n|---|---|---|---|---|---|\n"
for x in "$@"; do
    h=harness-${x%%@*}; [ -d "$h" ] || { echo "others: no $h" >&2; exit 2; }
    unset VSH_SPLIT
    case $x in *@*) grep -rq VSH_SPLIT "$h/tests" || { echo "others: $h knows no slices ($x)" >&2; exit 2; }; export VSH_SPLIT="${x#*@}" ;; esac
    n=$((n + 1)); ok=1; from=$(date +%s); : > "$log.this"
    echo "others: $x"
    (cd "$h" && reference_for_cargo) || exit 2
    if [ -x "$h/build-blood.sh" ]; then "$h/build-blood.sh" > "$log.one" 2>&1 || { tail -30 "$log.one"; ok=; }; fi
    if [ -n "$ok" ]; then { (cd "$h" && cargo test --release --locked --no-fail-fast); echo $? > "$log.rc"; } 2>&1 | tee "$log.this"; [ "$(cat "$log.rc")" = 0 ] || ok=; fi
    cat "$log.this" >> "$log"
    [ -n "$ok" ] && v=green || { v=FAILED; bad="$bad $x"; }
    table="$table| $x | $v | $(awk '/^test result/ { p += $4; f += $6; i += $8 } END { print p + 0 " | " f + 0 " | " i + 0 }' "$log.this") | $(($(date +%s) - from)) |\n"
done
rm -f "$log.one" "$log.this"
sum=$(awk '/^test result/ { p += $4; f += $6; i += $8 } END { print p + 0 " passed, " f + 0 " failed, " i + 0 " ignored" }' "$log")
[ -z "$bad" ] && word=green || word="FAILED ($bad )"
last="others: $word: $n harness(es): $sum${left:+; NOT run, not reached by this change:$left}; never here: ct"
# On a machine of GitHub's the table goes to the run's summary, the verdict first.
[ -z "${GITHUB_STEP_SUMMARY:-}" ] || { echo "### $last"; echo; printf "$table"; echo; echo "$(blood --version); $(cargo --version); $(git rev-parse HEAD)"; } >> "$GITHUB_STEP_SUMMARY"
echo "$last"
[ -z "$bad" ]
