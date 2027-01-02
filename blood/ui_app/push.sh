#!/bin/sh
# The one way to push a change of this folder: what is pushed is what was tested, on top of what is on main now.
#   push.sh <a workspace of its own; it is made anew>
# Rebases the commits of this checkout on origin/main, builds the program, for this system and for a Mac (a check alone misses what only a build
# refuses), runs the fast tests and AutoFill's library as C calls it, and pushes to main if all of them pass. A copy
# that is wiped in a secret's place is looked for as text (next.sh).
# When main moved meanwhile: ours was green and theirs was, so only the two together are new. Rebased, both builds and AutoFill's library again, and of the
# tests those in the files that either side changed: less than a minute, then pushed. ALL tests run right after, on what was pushed. If those are red (exit 4),
# whoever pushed mends or reverts it AT ONCE, before anything else.
# Never forces. The slow tests and the core's own are slow.sh's, after this: main is a landing that passed the fast gate; release/green names the last commit
# whose slow gate passed whole, and what is built for a person is built from that one.
set -eu
here=$(cd "$(dirname "$0")" && pwd); ws=${1:?the workspace to make}
root=$(git -C "$here" rev-parse --show-toplevel)
[ -z "$(git -C "$root" status --porcelain --untracked-files=no)" ] || { echo "push: commit or put aside what is changed first" >&2; exit 2; }
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
# No test, a Mac's above all, ever opens the installed app's folder or keychain: every workspace made here is held to the trial names.
unset VB_OVER_INSTALLED VB_KIND VB_FOR REPLACES_RELEASED VB_TRIAL VB_DRY_RUN
held() { python3 "$root/release/names.py" --check "$1" || { echo "push: $1 has not the names of a test build" >&2; exit 1; }; }
export GIT_COMMITTER_NAME=vulti-admin GIT_COMMITTER_EMAIL=32980929+vulti-admin@users.noreply.github.com
# The verdicts on what stays in memory hold for the machine code of this compiler and this LLVM: both are said.
llvms=$(ls /usr/lib/*/libLLVM.so.* 2> /dev/null | tr '\n' ' ')
VB_GATE=1 "$root/scripts/compiler.sh" push || exit 2
echo "push: $(blood --version), SHA-256 $(sha256sum < "$(command -v blood)" | cut -c1-16); libLLVM: ${BLOOD_LIBLLVM:-not named, so the newest of $llvms}; C: ${BLOOD_CC:-not named}; back end: ${BLOOD_RELEASE_CC:-not named}"
# The workspaces are made anew each time; what Blood has compiled of them before stays in stores of our own (db.sh says why), one for each workspace's path. They answer by the content of each source, and the program is the same, byte for byte, with them and without (VB_DB=off).
db_app=$("$here/db.sh" push-app "$ws"); db_mac=$("$here/db.sh" push-mac "$ws.mac")
tested= commit= short=
# The one line that changes main. VB_HOLD=<folder>: this tree waits for a word from outside before it goes out. The word is of this tree alone, in the file with the
# name of the commit it began with: "go", or anything else for no; asked before every try. On 2027-01-01 a word for the next tree let the one before it out.
began=$(git -C "$root" rev-parse HEAD)
out() {
    if [ -n "${VB_HOLD:-}" ]; then
        [ -s "$VB_HOLD/$began" ] || echo "push: held; the word goes into $VB_HOLD/$began"
        until [ -s "$VB_HOLD/$began" ]; do sleep "${VB_HOLD_EACH:-5}"; done
        [ "$(cat "$VB_HOLD/$began")" = go ] || { echo "push: the word for $began is no; nothing is pushed" >&2; exit 1; }
    fi
    git -C "$root" push -q origin HEAD:main
}
# No screen names another system's settings, keys or lock.
python3 "$here/names.py" || { echo "push: a text that names something of a Mac's has no row in core/os.blood" >&2; exit 1; }
# Every disk that a program gives the core can say whether a file is there (a save asks); every symbol has a shape on the systems that lack Apple's.
python3 "$here/disks.py" || { echo "push: a disk without checked_read or checked_remove" >&2; exit 1; }
python3 "$here/fields.py" || { echo "push: a field of a slot that is written and not read would stop every save" >&2; exit 1; }
python3 "$here/symbols.py" || { echo "push: a symbol without a shape" >&2; exit 1; }
# Every script can be read by macOS's own sh: Linux' reads what that one does not (checks/sh32.py).
python3 "$root/checks/sh32.py" || { echo "push: a script that the sh of a Mac cannot read" >&2; exit 1; }
# The file name of every package a release makes, without building one: one that release/check.py refuses stops here (release/file_names.py; under a second).
python3 "$root/release/file_names.py" > "$ws.names" || { grep '^file_names' "$ws.names" >&2; echo "push: a release's package has a name that no release may have" >&2; exit 1; }
# How large the packages are: none over 2 % larger than in the version before without a word why (release/sizes.py). And no packaging script keeps the crash text.
python3 "$root/release/sizes.py" check || { echo "push: a package grew, or sizes.md is not the table's (release/sizes.py)" >&2; exit 1; }
python3 "$root/checks/crash/text-broken.py" > "$ws.names" || { grep WRONG "$ws.names" >&2; echo "push: the crash text would be in a package (checks/crash/text-broken.py)" >&2; exit 1; }
# A tree that is held goes out by its own word alone.
sh "$root/checks/push-hold.sh" || { echo "push: a held tree may go out by another's word" >&2; exit 1; }
# One place names the compiler, and everything that builds Blood refuses another (scripts/compiler-check.sh; seconds).
sh "$root/scripts/compiler-check.sh" || { echo "push: something builds with another compiler than release/pins'" >&2; exit 1; }
# Every icon and the app's own mark are the released app's gold shield (decision 110): under a second.
sh "$root/checks/brand.sh" || { echo "push: an icon that is not the gold shield, or a red that is left" >&2; exit 1; }
# What the Windows runs compile first of all, against stand-ins: a call of system.c that has none there would end each of them in the build.
bash "$root/checks/windows/activation.sh" || { echo "push: checks/windows/activation.sh" >&2; exit 1; }
# Every text is in all ten languages. VULTI_SRC: the clone of the released app, beside Blood's.
vulti=${VULTI_SRC:-$(dirname "$BLOOD_SRC")/vulti}
[ -d "$vulti/i18n" ] || { echo "push: no clone of the released app at $vulti (VULTI_SRC): its words can't be compared" >&2; exit 2; }
python3 "$here/help-check.py" "$vulti" || { echo "push: the Help is out of step with the site's" >&2; exit 1; }
python3 "$here/words.py" "$vulti" || { echo "push: a text that is not in every language" >&2; exit 1; }
# The pins of the proofs are of this tree, and each proof's stager still finds in it what it was made of (ten seconds, no prover; `--inputs` names what it
# wants of the machine). After a change of a pinned source: pin-inputs.py --since <before>; a stager that stops is for whoever keeps the proofs.
said=$(python3 -B "$root/verification/check-evidence.py" 2>&1) || { echo "$said" >&2; echo "push: the evidence is not of this tree" >&2; exit 1; }
said=$(VULTI_RUST=${VULTI_RUST:-$vulti} python3 -B "$root/verification/stagers.py" 2>&1) || { echo "$said" >&2; echo "push: a proof is no longer of this source, or could not be looked at" >&2; exit 1; }
# No text of a test in the release build's sources: seconds here, where the word on it (release/gate.sh, in slow.sh) comes after the push.
{ rm -rf "$ws.release" && VB_FOR=macos VB_KIND=release VB_GATE=1 VULTI_TEAM=GATE000000 VULTI_CHROME_ID=- VULTI_EDGE_ID=- "$here/workspace.sh" "$ws.release" > /dev/null \
    && python3 "$root/release/names.py" --check "$ws.release" && python3 "$root/release/source.py" "$ws.release"; } || { echo "push: a release build would hold what is a test's" >&2; exit 1; }
rm -rf "$ws.release"
# The AutoFill extension's library is made of this folder's core too, and nothing of the app calls it: a new need of app.fill's shows there alone.
fill=$root/mac/ui-shell/extensions/fill
out=$(mktemp); trap 'rm -f "$out" "$out.fill" "$out.devices" "$out.next" "$out.steps" "$out.others"' EXIT
# The files of both workspaces, this system's and a Mac's, as one number.
files() { (cd "$ws" && find . -type f ! -path './.blood/*' ! -name built; cd "$here" && find on_mac -type f) | LC_ALL=C sort | (cd "$ws"; while IFS= read -r f; do case $f in on_mac/*) sha256sum "$here/$f";; *) sha256sum "$f";; esac; done; find "$fill" -type f -exec cat {} +) | sha256sum; }
# The tests in the files that changed on either side since both began, by their names.
some() {
    from=$(git -C "$root" merge-base "$first" HEAD)
    set --
    for f in $(git -C "$root" diff --name-only "$from" HEAD -- blood/ui_app/tests); do
        [ -f "$root/$f" ] || continue
        # Up to the first quote or backslash: -k takes a part of a name.
        while IFS= read -r name; do [ -n "$name" ] && set -- "$@" -k "$name"; done <<L
$(sed -n 's/^test "\([^"\\]*\).*/\1/p' "$root/$f")
L
    done
    [ $# -gt 0 ] || { echo "push: neither side changed a test"; return 0; }
    (cd "$ws" && env ${db_app:+BLOOD_DB="$db_app"} blood test app --skip-tag slow "$@" < /dev/null)
}
# A rebase would take a merged branch apart, and make its commits anew: where there is a merge among ours, main is merged in instead.
onto() {
    if [ -z "$(git -C "$root" rev-list --merges origin/main..HEAD)" ]; then git -C "$root" rebase -q origin/main; return; fi
    git -C "$root" merge-base --is-ancestor origin/main HEAD && return
    GIT_AUTHOR_NAME=$GIT_COMMITTER_NAME GIT_AUTHOR_EMAIL=$GIT_COMMITTER_EMAIL git -C "$root" merge -q -m "Merge main" origin/main
}
first=$(git -C "$root" merge-base HEAD origin/main)
for try in 1 2 3 4 5 6 7 8 9 10 11 12; do
    git -C "$root" fetch -q origin main || { echo "push: no answer from GitHub" >&2; sleep 3; continue; }
    onto || { echo "push: a conflict to mend" >&2; exit 1; }
    # Asked with what goes out, after each merge: a commit that once is in main's history can't be taken out of it.
    python3 "$here/kept_out.py" HEAD || { echo "push: nothing is pushed" >&2; exit 1; }
    # A merge that was left half done.
    if git -C "$root" grep -nE '^(<{7}|>{7}) ' HEAD -- >&2; then echo "push: a conflict's marks are in the tree" >&2; exit 1; fi
    if [ -n "$tested" ]; then
        # Nothing came that the program is built from: pushed at once, before main moves again.
        if ! git -C "$root" diff --name-only "$commit" HEAD | grep -qE '^(blood|mac/blood-ffi|mac/ui-shell/extensions/fill)/'; then
            out && { echo "push: pushed; what came since the test is not in the program"; exit 0; }
            continue
        fi
    fi
    rm -rf "$ws"; "$here/workspace.sh" "$ws"; held "$ws"
    # A line of the lists of broken copies that breaks nothing any more proves nothing: whoever changed the code under it mends the line (three seconds).
    said=$(sh "$here/stale.sh" "$ws" 2>&1) || { echo "$said" >&2; echo "push: a broken copy that breaks nothing (stale.sh); nothing is pushed" >&2; exit 1; }
    now=$(files)
    if [ -n "$tested" ]; then short=1; fi
    if [ "$now" = "$tested" ]; then
        # The same files as were tested: that test stands.
        commit=$(git -C "$root" rev-parse HEAD)
        out && { echo "push: pushed; the files are those that were tested"; exit 0; }
        continue
    fi
    # What only a Mac links is compiled beside the tests, up to Apple's linker: nothing else here would notice a mistake in it.
    rm -rf "$ws.mac"; VB_FOR=macos "$here/workspace.sh" "$ws.mac" > /dev/null; held "$ws.mac"
    # Both: a build to IR compiles only what the program reaches (a function nothing calls went through with a type error, 2026-12-31), and a
    # check sees every function: also the body of one marked for another system (@target on a @c_fn; tried with a type error in one marked
    # macos, windows, linux: refused here each time). The mark goes on nothing else that has a body. The check first: the IR is no input of it.
    # The packages beside the app are named: `blood check app` alone passes over a function of theirs that nothing calls (tried in each).
    (cd "$ws.mac" && "$here/kept.sh" push-mac-types "$ws.mac" blood check app shell/ui_shell shell/ui_keys apple_glass \
        && env ${db_mac:+BLOOD_DB="$db_mac"} "$here/kept.sh" push-mac "$ws.mac" blood build app.main --target macos-arm64 --emit ir -o "$ws.mac/ir") > "$out" 2>&1 & mac=$!
    "$fill/test.sh" "$ws.fill" > "$out.fill" 2>&1 & autofill=$!
    "$here/others.sh" "$ws.others" > "$out.others" 2>&1 & others=$!
    # The core's own tests (scripts/check.sh and check-others.sh) are the slow gate's, which runs after the landing: here it is said which of them the push owes.
    echo "push: the core's own tests are NOT run here; owed to the slow gate: $(python3 "$root/scripts/changed.py" origin/main 2> /dev/null | tr '\n' ' ' || :)"
    # Once: when main moved, what came was looked at by whoever pushed it.
    next=; if [ -z "$short" ]; then "$here/next.sh" "$ws.next" > "$out.next" 2>&1 & next=$!; fi
    # The walks of checks/walks still build, and a few go.
    "$here/../../checks/walks/gate.sh" "$ws.steps" > "$out.steps" 2>&1 & steps=$!
    good=1
    (cd "$ws" && env ${db_app:+BLOOD_DB="$db_app"} blood build app.main -o "$ws/built") || { echo "push: it does not build; nothing is pushed" >&2; good=0; }
    # What compiles beside the debug build is waited for BEFORE the tests begin: tests that wait on clocks ran out of time with four compilers beside them
    # (one of 27 s under a limit of 30, in 3 of 4 runs on 2026-12-30). On cores that are busy either way it costs nothing; with everything cached, a minute.
    if wait $mac; then grep '^kept:' "$out" || :; echo "push: the Mac's part: type-checked (every function of app, shell/ui_shell, shell/ui_keys, apple_glass) and compiled to IR (macos-arm64, what the program reaches); not linked or run"; else cat "$out" >&2; echo "push: the Mac's part does not compile; nothing is pushed" >&2; good=0; fi
    wait $steps || { cat "$out.steps" >&2; echo "push: the walks (checks/walks/gate.sh); nothing is pushed" >&2; good=0; }
    if wait $others; then grep -E '^(kept|others):' "$out.others"; else cat "$out.others" >&2; echo "push: the Windows, the Android or the iPhone app; nothing is pushed" >&2; good=0; fi
    wait $autofill || { cat "$out.fill" >&2; echo "push: AutoFill's library ($fill) fails; nothing is pushed" >&2; good=0; }
    if [ -n "$next" ]; then wait $next || { good=0; echo "push: a copy is wiped in place of a secret (next.sh); nothing is pushed" >&2; }; cat "$out.next" >&2; fi
    # Two and three devices, as programs of their own: on 2026-12-27 a fault of theirs that no test here has was pushed. Then on their folder, whether the disk
    # tells a session of the vault from one of its decoy (ui_secure/app/onlooker.py; with one device, a minute and a half: slow.sh has both).
    rm -rf "$ws.devices"; walks=
    if [ $good = 1 ]; then { "$here/devices.sh" "$ws/built" "$ws.devices" && python3 "$here/../ui_secure/app/onlooker.py" "$ws/built" "$ws.devices" one; } > "$out.devices" 2>&1 & walks=$!; fi
    if [ $good = 1 ] && [ -z "$short" ]; then (cd "$ws" && env ${db_app:+BLOOD_DB="$db_app"} blood test app --skip-tag slow --slowest 6 < /dev/null) || { echo "push: not all green; nothing is pushed" >&2; good=0; }; fi
    if [ $good = 1 ] && [ -n "$short" ]; then some || { echo "push: the two together are not green; nothing is pushed" >&2; good=0; }; fi
    if [ -n "$walks" ]; then wait $walks || { cat "$out.devices" >&2; echo "push: two or three devices fail (devices.sh), or the disk tells the vault from its decoy (onlooker.py); nothing is pushed" >&2; good=0; }; fi
    rm -rf "$ws.others" "$ws.mac" "$ws.steps" "$ws.fill" "$ws.next" "$ws.next.said"
    [ $good = 1 ] || exit 1
    tested=$now; commit=$(git -C "$root" rev-parse HEAD)
    if out; then
        [ -n "$short" ] || { echo "push: pushed"; exit 0; }
        echo "push: pushed after the tests of what changed; now all of them, on what was pushed"
        (cd "$ws" && env ${db_app:+BLOOD_DB="$db_app"} blood test app --skip-tag slow --slowest 6 < /dev/null) && { echo "push: all green"; exit 0; }
        echo "push: MAIN IS RED at $(git -C "$root" rev-parse --short HEAD). Mend or revert it now, and say so." >&2
        exit 4
    fi
    echo "push: main has moved; again (try $try)"
done
echo "push: main moved every time; nothing is pushed" >&2
exit 1
