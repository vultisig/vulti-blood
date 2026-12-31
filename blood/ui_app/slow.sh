#!/bin/sh
# The slow tests, which push.sh does not run: those that hide a key in a picture, or hold values at the edge of what fits. Whoever has pushed under
# blood/ runs it on what is on main then, and says what it said (CONTRIBUTING.md). About sixteen minutes on 4 idle cores.
#   slow.sh <a workspace of its own; it is made anew>        VB_MADE=1: it is there already, and tested as it is
# All of them in one release program, one after another: hiding a key in a picture uses every core by itself, and with four side by side (until
# 2026-12-27) the longest took 140 of its 180 seconds on an idle machine, so that on a busy one it failed and passed alone. Now the longest takes 84.
# One that fails has failed; it runs once more only to say whether it does so again. A line for each: ok, FAILED. Exit 1 with one that failed, 2 when
# they could not be run.
set -u
here=$(cd "$(dirname "$0")" && pwd); ws=${1:?the workspace}
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
unset VB_OVER_INSTALLED VB_KIND VB_FOR REPLACES_RELEASED VB_TRIAL
if [ -z "${VB_MADE:-}" ]; then
    echo "slow: at $(git -C "$here" rev-parse --short HEAD)$([ -z "$(git -C "$here" status --porcelain --untracked-files=no)" ] || echo ', with changes that are not committed')"
    rm -rf "$ws"; sh "$here/workspace.sh" "$ws" > /dev/null || exit 2
fi
# As in push.sh: never the installed app's names in a test.
python3 "$here/../../release/names.py" --check "$ws" || { echo "slow: $ws has not the names of a test build" >&2; exit 2; }
cd "$ws" || exit 2
# The verdicts on what stays in memory hold for the machine code of this compiler and this LLVM: both are said.
echo "slow: $(blood --version), SHA-256 $(sha256sum < "$(command -v blood)" | cut -c1-16); libLLVM: ${BLOOD_LIBLLVM:-not named, so the newest of $(ls /usr/lib/*/libLLVM.so.* 2> /dev/null | tr '\n' ' ')}; C: ${BLOOD_CC:-not named}; back end: ${BLOOD_RELEASE_CC:-not named}"
# From nothing, each time: "main is green" rests on this run, and must not rest on a store (db.sh). VB_SLOW_DB=1 takes one, for a look and not for that word.
db=; [ -z "${VB_SLOW_DB:-}" ] || db=$("$here/db.sh" slow-app "$ws"); [ -z "$db" ] || export BLOOD_DB=$db
[ -n "$db" ] || { unset BLOOD_DB; export VB_DB=off; }
export BLOOD_JOBS=1
four=; [ "$(getconf _NPROCESSORS_ONLN)" -gt 4 ] && command -v taskset > /dev/null && four='taskset -c 0-3'
python3 - "$four" <<'P'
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
    print(f"{'ok' if good(c) else 'FAILED':9} {c['name']}", flush=True)
    if not good(c):
        bad += 1
        print("          " + (c["refusal"] or c["observation"]["detail"] or c["observation"]["stop"]).splitlines()[0][:400], flush=True)
        again = run(c["name"])
        print("          once more: " + ("it passed" if again["ok"] and again["picked"] == 1 else "it failed again"), flush=True)
print(f"slow: {len(all['choices'])} tests, {bad} failed")
if len(all["choices"]) != want or not want: sys.exit(print(f"slow: {want} tests have the tag") or 2)
sys.exit(1 if bad else 0)
P
end=$?
[ $end -le 1 ] || exit $end
# On a release program with its symbols. Whether the disk tells a session of the vault from one of its decoy, with one device and with two (some five
# minutes); the walks; and whether a secret stays in memory after any of their steps, on the stack too (ui_secure/app/steps.py, two
# minutes); a disk that never comes back (never.py, one); and whether a file of the vault or of its decoy says which it is (files_tell.py).
rm -rf "$ws.eye" "$ws.eye.devices" "$ws.eye.walk"
look() { # what it is called, then the command: its last line, or all of it when it fails
    said=$1; shift
    if "$@" > "$ws.eye.said" 2>&1; then echo "slow: $said: $(tail -1 "$ws.eye.said")"; else echo "FAILED    $said:"; tail -14 "$ws.eye.said"; end=1; return 1; fi
}
# With every core: BLOOD_JOBS=1 is for the tests above, which must run one after another, and held this build to one core too (29 minutes on 4).
if look "the program" env -u BLOOD_JOBS blood build app.main --release --symbols -o "$ws.eye"; then
    if look "devices.sh" "$here/devices.sh" "$ws.eye" "$ws.eye.devices"; then look "onlooker.py" python3 "$here/../ui_secure/app/onlooker.py" "$ws.eye" "$ws.eye.devices" || {
        # Red, the devices' folder stays: what it saw may lie in that folder, not in the program. Test vaults only.
        rm -rf "$ws.onlooker-red"; mv "$ws.eye.devices" "$ws.onlooker-red"; echo "slow: the devices are kept in $ws.onlooker-red"; }; fi
    # The same beside other work: a save takes the vault longer than its decoy, and on a busy machine that would show.
    if [ -d "$ws.eye.devices" ]; then look "onlooker.py, beside other work" python3 "$here/../ui_secure/app/onlooker.py" busy "$ws.eye" "$ws.eye.devices" two || :; fi
    # Nothing of a test in a release build of the same app, and the check that says so can still fail (release/gate.sh; some four minutes).
    look "release gate" sh "$here/../../release/gate.sh" "$ws.eye" "$ws.eye.release" || :
    if look "walk.sh" "$here/walk.sh" "$ws.eye" "$ws.eye.walk"; then look "steps.py" python3 "$here/../ui_secure/app/steps.py" "$ws.eye" "$ws.eye.walk" || :; look "pasted.py" python3 "$here/pasted.py" "$ws.eye" "$ws.eye.walk" || :; look "never.py" python3 "$here/never.py" "$ws.eye" "$ws.eye.walk" || :; look "files_tell.py" python3 "$here/../ui_secure/app/files_tell.py" "$ws.eye" "$ws.eye.walk" || :; fi
fi
rm -rf "$ws.eye" "$ws.eye.devices" "$ws.eye.walk"
# The iPhone's own entry, worked by its scripts without a screen: a vault is made with its picture alone, and opened again (ios/ui_shell/check/walk.sh; five
# minutes, with the 0.0.25 compiler that next.sh builds once). It says nothing of UIKit, the sheets or the Keychain.
R=${VB_NEXT:-$HOME/.cache/vulti-blood-0.0.25}; ios=$here/../../ios/ui_shell
iphone() {
    [ -x "$R/app-check-bin/blood" ] || { echo "no 0.0.25 compiler in $R: next.sh builds it, once"; return 1; }
    ( unset BLOOD_JOBS BLOOD_DB; export PATH="$R/app-check-bin:$PATH" BLOOD_STD_STORE="$R/app-check-std" BLOOD_CACHE_DIR="$R/use/iphone"
      sh "$ios/check/types.sh" "$ws.iphone" && sh "$ios/check/walk.sh" "$ws.iphone" "$ws.iphone.walk" "$ios/scripts/first.txt" "$ios/scripts/again.txt" ) || return 1
    echo "made and opened again; no UIKit, no Keychain"
}
rm -rf "$ws.iphone" "$ws.iphone.walk"; look "the iPhone's entry" iphone || :; rm -rf "$ws.iphone" "$ws.iphone.walk"
# The core beside the app: the root workspace's tests against the Blood modules, with the ones a plain `cargo test` leaves out (the hide vectors:
# 23 minutes), on the compiler of BLOOD_VERSION, which is not the app's. VB_SLOW_BASE=<the commit this gate last said green of>: only what the
# files changed since can reach (scripts/changed.py; what it cannot place runs everything); without it, everything: 32 + 23 minutes on 4 cores.
# From an empty target folder, which goes afterwards (5 GB at its largest).
look "the core (scripts/check.sh --slow)" env -u BLOOD_JOBS CARGO_TARGET_DIR="$ws.eye.rust" VB_ROOT_BLOOD="${VB_ROOT_BLOOD:-$HOME/.blood/bin/blood}" \
    "$here/../../scripts/check.sh" --slow ${VB_SLOW_BASE:+--changed "$VB_SLOW_BASE"} || :
rm -rf "$ws.eye.rust"
# The 24 harnesses outside the root workspace (scripts/check-others.sh): those the files changed since VB_SLOW_BASE can reach. All of them
# take 137 minutes on 4 cores and are not this gate's: they are owed before a release and whenever BLOOD_VERSION moves.
if [ -n "${VB_SLOW_BASE:-}" ]; then
    look "the harnesses outside the root (scripts/check-others.sh --changed $VB_SLOW_BASE)" env -u BLOOD_JOBS CARGO_TARGET_DIR="$ws.eye.rust" \
        VB_ROOT_BLOOD="${VB_ROOT_BLOOD:-$HOME/.blood/bin/blood}" "$here/../../scripts/check-others.sh" --changed "$VB_SLOW_BASE" || :
    rm -rf "$ws.eye.rust"
else
    echo "slow: the 24 outside harnesses: not run here (no VB_SLOW_BASE; scripts/check-others.sh runs them, 137 minutes)"
fi
exit $end
