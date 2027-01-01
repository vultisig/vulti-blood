#!/bin/sh
# The slow tests, which push.sh does not run: those that hide a key in a picture, or hold values at the edge of what fits. Whoever has pushed under
# blood/ runs it on what is on main then, and says what it said (CONTRIBUTING.md). About sixteen minutes on 4 idle cores.
#   slow.sh <a workspace of its own; it is made anew> [part ...]       VB_MADE=1: it is there already, and tested as it is
# The parts, each by name, so that they can run at the same time on machines of their own (.github/workflows/gate.yml); with none named, all of
# them here, one after another, as before:
#   tests     the slow tests, in one release program, one after another
#   devices   the release program: two and three devices, the onlooker, the onlooker beside other work
#   gate      the release program: nothing of a test in a release build (release/gate.sh)
#   walk      the release program: the walk, then steps.py, pasted.py, never.py, files_tell.py on what it left
#   asks      the release program: two devices by iroh's relay alone, open and locked in turn, ask each other for a code (checks/net/iroh/app/gate.sh; needs root, and
#             fetches the relay once by its SHA-256). Where it cannot run it is NOT RUN, never green; named, that is an error
#   iphone    the iPhone's own entry
#   fresh     the Linux package, built, and started by an account that has nothing yet: a vault made, started again, opened (checks/linux/fresh.sh; root and a
#             desktop's tools). Where it cannot run it is NOT RUN, never green; named, that is an error
#   notices   each app's program, compiled for its system, held to the licence notices, both ways (checks/notices/linked.sh; clang-18; 7 minutes)
#   core      the root workspace's tests but vb-picture_key's (scripts/check.sh --but-picture-key)
#   vectors   vb-picture_key's, with those a plain `cargo test` leaves out for their minutes (scripts/check.sh --picture-key). core and vectors together are
#             scripts/check.sh --slow: neither is the core's tests alone
#   others    the 24 harnesses outside the root workspace (scripts/check-others.sh): only where named, or with VB_SLOW_BASE
# Each part ends in a line "slow: part <name>: green|FAILED at <the commit>", and the run in one line that names them all: a part that is not
# in that line as green is not green, whatever else is.
# All of them in one release program, one after another: hiding a key in a picture uses every core by itself, and with four side by side (until
# 2026-12-27) the longest took 140 of its 180 seconds on an idle machine, so that on a busy one it failed and passed alone. Now the longest takes 84.
# One that fails has failed; it runs once more only to say whether it does so again. A line for each: ok, FAILED. Exit 1 with one that failed, 2 when
# they could not be run.
set -u
here=$(cd "$(dirname "$0")" && pwd); ws=${1:?the workspace}; shift
all="tests devices gate walk asks iphone fresh notices core vectors others"; named=$*; parts=${named:-$all}
for p in $parts; do case " $all " in *" $p "*) ;; *) echo "slow: no part '$p' (there are: $all)" >&2; exit 2 ;; esac; done
want() { case " $parts " in *" $1 "*) return 0 ;; esac; return 1; }
at=$(git -C "$here" rev-parse HEAD)$([ -z "$(git -C "$here" status --porcelain --untracked-files=no)" ] || echo '+changes')
green=; red=; end=0
begin() { before=$end; end=0; }                 # a part begins: what it does to $end is its own
ended() { if [ $end = 0 ]; then green="$green $1"; v=green; else red="$red $1"; v=FAILED; fi; echo "slow: part $1: $v at $at"; [ $before = 0 ] || end=$before; }
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
unset VB_OVER_INSTALLED VB_KIND VB_FOR REPLACES_RELEASED VB_TRIAL
# The app's workspace and its compiler: for the parts that are of the app.
if want tests || want devices || want gate || want walk || want asks; then
if [ -z "${VB_MADE:-}" ]; then
    echo "slow: at $(git -C "$here" rev-parse --short HEAD)$([ -z "$(git -C "$here" status --porcelain --untracked-files=no)" ] || echo ', with changes that are not committed')"
    rm -rf "$ws"; sh "$here/workspace.sh" "$ws" > /dev/null || exit 2
fi
# As in push.sh: never the installed app's names in a test.
python3 "$here/../../release/names.py" --check "$ws" || { echo "slow: $ws has not the names of a test build" >&2; exit 2; }
cd "$ws" || exit 2
# The verdicts on what stays in memory hold for the machine code of this compiler and this LLVM: both are said.
llvms=$(ls /usr/lib/*/libLLVM.so.* 2> /dev/null | tr '\n' ' ')
VB_GATE=1 "$here/../../scripts/compiler.sh" slow || exit 2
echo "slow: $(blood --version), SHA-256 $(sha256sum < "$(command -v blood)" | cut -c1-16); libLLVM: ${BLOOD_LIBLLVM:-not named, so the newest of $llvms}; C: ${BLOOD_CC:-not named}; back end: ${BLOOD_RELEASE_CC:-not named}"
# From nothing, each time: "main is green" rests on this run, and must not rest on a store (db.sh). VB_SLOW_DB=1 takes one, for a look and not for that word.
db=; [ -z "${VB_SLOW_DB:-}" ] || db=$("$here/db.sh" slow-app "$ws"); [ -z "$db" ] || export BLOOD_DB=$db
[ -n "$db" ] || { unset BLOOD_DB; export VB_DB=off; }
fi
if want tests; then begin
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
        # All that it said: its own words come first, and the check that failed after them (2026-12-31: only "15 places: 3 with the old picture" stood here).
        for l in (c["refusal"] or c["observation"]["detail"] or c["observation"]["stop"]).splitlines()[:12]: print("          " + l[:400], flush=True)
        again = run(c["name"])
        print("          once more: " + ("it passed" if again["ok"] and again["picked"] == 1 else "it failed again"), flush=True)
print(f"slow: {len(all['choices'])} tests, {bad} failed")
if len(all["choices"]) != want or not want: sys.exit(print(f"slow: {want} tests have the tag") or 2)
sys.exit(1 if bad else 0)
P
end=$?
[ $end -le 1 ] || exit $end
ended tests; fi
# On a release program with its symbols. Whether the disk tells a session of the vault from one of its decoy, with one device and with two (some five
# minutes); the walks; and whether a secret stays in memory after any of their steps, on the stack too (ui_secure/app/steps.py, two
# minutes); a disk that never comes back (never.py, one); and whether a file of the vault or of its decoy says which it is (files_tell.py).
rm -rf "$ws.eye" "$ws.eye.devices" "$ws.eye.walk"
look() { # what it is called, then the command: its last line, or all of it when it fails
    said=$1; shift
    if "$@" > "$ws.eye.said" 2>&1; then echo "slow: $said: $(tail -1 "$ws.eye.said")"; else echo "FAILED    $said:"; tail -14 "$ws.eye.said"; end=1; return 1; fi
}
# With every core: BLOOD_JOBS=1 is for the tests above, which must run one after another, and held this build to one core too (29 minutes on 4).
# Built once for the four parts that are of it; a part whose program does not build has failed.
built=
program() {
    [ -n "$built" ] || { if look "the program" env -u BLOOD_JOBS blood build app.main --release --symbols -o "$ws.eye"; then built=yes; else built=no; fi; }
    [ "$built" = yes ] || { end=1; return 1; }
}
if want devices; then begin
    if program; then
    if look "devices.sh" "$here/devices.sh" "$ws.eye" "$ws.eye.devices"; then look "onlooker.py" python3 "$here/../ui_secure/app/onlooker.py" "$ws.eye" "$ws.eye.devices" || {
        # Red, the devices' folder stays: what it saw may lie in that folder, not in the program. Test vaults only.
        rm -rf "$ws.onlooker-red"; mv "$ws.eye.devices" "$ws.onlooker-red"; echo "slow: the devices are kept in $ws.onlooker-red"; }; fi
    # The same beside other work: a save takes the vault longer than its decoy, and on a busy machine that would show.
    if [ -d "$ws.eye.devices" ]; then look "onlooker.py, beside other work" python3 "$here/../ui_secure/app/onlooker.py" busy "$ws.eye" "$ws.eye.devices" two || :; fi
    fi
ended devices; fi
if want gate; then begin
    # Nothing of a test in a release build of the same app, and the check that says so can still fail (release/gate.sh; some four minutes).
    if program; then look "release gate" sh "$here/../../release/gate.sh" "$ws.eye" "$ws.eye.release" || :; fi
ended gate; fi
if want walk; then begin
    if program; then
    if look "walk.sh" "$here/walk.sh" "$ws.eye" "$ws.eye.walk"; then look "steps.py" python3 "$here/../ui_secure/app/steps.py" "$ws.eye" "$ws.eye.walk" || :; look "pasted.py" python3 "$here/pasted.py" "$ws.eye" "$ws.eye.walk" || :; look "never.py" python3 "$here/never.py" "$ws.eye" "$ws.eye.walk" || :; look "files_tell.py" python3 "$here/../ui_secure/app/files_tell.py" "$ws.eye" "$ws.eye.walk" || :; fi
    fi
ended walk; fi
if want asks; then begin; ran=yes
    if program; then
    rm -rf "$ws.asks"; sh "$here/../../checks/net/iroh/app/gate.sh" "$ws.eye" "$ws.asks" > "$ws.eye.said" 2>&1; r=$?
    case $r in
        0) echo "slow: asks: $(tail -1 "$ws.eye.said")" ;;
        3) ran=; echo "slow: $(tail -1 "$ws.eye.said")"; [ -z "$named" ] || before=2 ;;
        *) echo "FAILED    asks:"; tail -14 "$ws.eye.said"; end=1 ;;
    esac
    rm -rf "$ws.asks"
    fi
if [ -n "$ran" ]; then ended asks; else end=$before; echo "slow: part asks: NOT RUN at $at"; fi; fi
rm -rf "$ws.eye" "$ws.eye.devices" "$ws.eye.walk"
# The iPhone's own entry, worked by its scripts without a screen: a vault is made with its picture alone, and opened again (ios/ui_shell/check/walk.sh; five
# minutes). It says nothing of UIKit, the sheets or the Keychain.
ios=$here/../../ios/ui_shell
iphone() {
    ( unset BLOOD_JOBS BLOOD_DB
      sh "$ios/check/types.sh" "$ws.iphone" && sh "$ios/check/walk.sh" "$ws.iphone" "$ws.iphone.walk" "$ios/scripts/first.txt" "$ios/scripts/again.txt" ) || return 1
    echo "made and opened again; no UIKit, no Keychain"
}
if want iphone; then begin; rm -rf "$ws.iphone" "$ws.iphone.walk"; look "the iPhone's entry" iphone || :; rm -rf "$ws.iphone" "$ws.iphone.walk"; ended iphone; fi
if want fresh; then begin; ran=yes
    sh "$here/../../checks/linux/fresh.sh" "$ws.fresh" > "$ws.fresh.said" 2>&1; r=$?
    case $r in
        0) echo "slow: fresh: $(tail -1 "$ws.fresh.said")" ;;
        3) ran=; echo "slow: $(tail -1 "$ws.fresh.said")"; [ -z "$named" ] || before=2 ;;
        *) echo "FAILED    fresh:"; grep '^FAIL' "$ws.fresh.said" || tail -14 "$ws.fresh.said"; end=1 ;;
    esac
    rm -rf "$ws.fresh"
if [ -n "$ran" ]; then ended fresh; else end=$before; echo "slow: part fresh: NOT RUN at $at"; fi; fi
# Every part that is linked has its notice in that app, and no app gives notice of what is not in it.
if want notices; then begin; rm -rf "$ws.notices"; look "the licence notices" "$here/../../checks/notices/linked.sh" "$ws.notices" || :; rm -rf "$ws.notices"; ended notices; fi
# The core beside the app: the root workspace's tests against the Blood modules, with the ones a plain `cargo test` leaves out (the hide vectors:
# 23 minutes), on the same compiler as the app (release/pins). VB_SLOW_BASE=<the commit this gate last said green of>: only what the
# files changed since can reach (scripts/changed.py; what it cannot place runs everything); without it, everything: 32 + 23 minutes on 4 cores.
# From an empty target folder, which goes afterwards (5 GB at its largest).
if want core; then begin
look "the core (scripts/check.sh --but-picture-key)" env -u BLOOD_JOBS CARGO_TARGET_DIR="$ws.eye.rust" \
    "$here/../../scripts/check.sh" --but-picture-key ${VB_SLOW_BASE:+--changed "$VB_SLOW_BASE"} || :
ended core; fi
if want vectors; then begin
look "the core's picture key (scripts/check.sh --picture-key)" env -u BLOOD_JOBS CARGO_TARGET_DIR="$ws.eye.rust" \
    "$here/../../scripts/check.sh" --picture-key ${VB_SLOW_BASE:+--changed "$VB_SLOW_BASE"} || :
ended vectors; fi
rm -rf "$ws.eye.rust"
# The 24 harnesses outside the root workspace (scripts/check-others.sh): those the files changed since VB_SLOW_BASE can reach. All of them
# take 137 minutes on 4 cores and are not this gate's: they are owed before a release and whenever the compiler in release/pins moves.
# Named as a part: all of them, or with VB_SLOW_BASE those it reaches. Not named: only with VB_SLOW_BASE.
if want others && { [ -n "$named" ] || [ -n "${VB_SLOW_BASE:-}" ]; }; then begin
    look "the harnesses outside the root (scripts/check-others.sh${VB_SLOW_BASE:+ --changed $VB_SLOW_BASE})" env -u BLOOD_JOBS CARGO_TARGET_DIR="$ws.eye.rust" \
        "$here/../../scripts/check-others.sh" ${VB_SLOW_BASE:+--changed "$VB_SLOW_BASE"} || :
    rm -rf "$ws.eye.rust"
ended others; elif want others; then
    echo "slow: the 24 outside harnesses: not run here (no VB_SLOW_BASE; scripts/check-others.sh runs them, 137 minutes)"
fi
not=; for p in $all; do case " $green $red " in *" $p "*) ;; *) not="$not $p" ;; esac; done
echo "slow: $at: green:${green:- none}; FAILED:${red:- none}; NOT RUN:${not:- none}"
exit $end
