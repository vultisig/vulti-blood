#!/bin/sh
# The one way to push a change of this folder: what is pushed is what was tested, on top of what is on main now.
#   push.sh <a workspace of its own; it is made anew>
# Rebases the commits of this checkout on origin/main, builds the program, for this system and for a Mac (a check alone misses what only a build
# refuses), runs the fast tests and AutoFill's library as C calls it, and pushes to main if all of them pass and main has not moved; else it starts again.
# Never forces. The slow tests are test.sh's.
set -eu
here=$(cd "$(dirname "$0")" && pwd); ws=${1:?the workspace to make}
root=$(git -C "$here" rev-parse --show-toplevel)
[ -z "$(git -C "$root" status --porcelain --untracked-files=no)" ] || { echo "push: commit or put aside what is changed first" >&2; exit 2; }
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
export GIT_COMMITTER_NAME=vulti-admin GIT_COMMITTER_EMAIL=32980929+vulti-admin@users.noreply.github.com
tested= commit=
# The AutoFill extension's library is made of this folder's core too, and nothing of the app calls it: a new need of app.fill's shows there alone.
fill=$root/mac/ui-shell/extensions/fill
out=$(mktemp); trap 'rm -f "$out" "$out.fill"' EXIT
# The files of both workspaces, this system's and a Mac's, as one number.
files() { (cd "$ws" && find . -type f ! -path './.blood/*' ! -name built; cd "$here" && find on_mac -type f) | LC_ALL=C sort | (cd "$ws"; while IFS= read -r f; do case $f in on_mac/*) sha256sum "$here/$f";; *) sha256sum "$f";; esac; done; find "$fill" -type f -exec cat {} +) | sha256sum; }
for try in 1 2 3 4 5 6 7 8 9 10 11 12; do
    git -C "$root" fetch -q origin main || { echo "push: no answer from GitHub" >&2; sleep 3; continue; }
    git -C "$root" rebase -q origin/main || { echo "push: a conflict to mend" >&2; exit 1; }
    if [ -n "$tested" ]; then
        # Nothing came that the program is built from: pushed at once, before main moves again.
        if ! git -C "$root" diff --name-only "$commit" HEAD | grep -qE '^(blood|mac/blood-ffi|mac/ui-shell/extensions/fill)/'; then
            git -C "$root" push -q origin HEAD:main && { echo "push: pushed; what came since the test is not in the program"; exit 0; }
            continue
        fi
    fi
    rm -rf "$ws"; "$here/workspace.sh" "$ws"
    now=$(files)
    if [ "$now" = "$tested" ]; then
        # The same files as were tested: that test stands.
        commit=$(git -C "$root" rev-parse HEAD)
        git -C "$root" push -q origin HEAD:main && { echo "push: pushed; the files are those that were tested"; exit 0; }
        continue
    fi
    # What only a Mac links is compiled beside the tests, up to Apple's linker: nothing else here would notice a mistake in it.
    rm -rf "$ws.mac"; VB_FOR=macos "$here/workspace.sh" "$ws.mac" > /dev/null
    (cd "$ws.mac" && blood build app.main --target macos-arm64 --emit ir -o "$ws.mac/ir") > "$out" 2>&1 & mac=$!
    "$fill/test.sh" "$ws.fill" > "$out.fill" 2>&1 & autofill=$!
    good=1
    (cd "$ws" && blood build app.main -o "$ws/built") || { echo "push: it does not build; nothing is pushed" >&2; good=0; }
    if [ $good = 1 ]; then (cd "$ws" && blood test app --skip-tag slow < /dev/null) || { echo "push: not all green; nothing is pushed" >&2; good=0; }; fi
    wait $mac || { cat "$out" >&2; echo "push: the Mac's part does not compile; nothing is pushed" >&2; good=0; }
    wait $autofill || { cat "$out.fill" >&2; echo "push: AutoFill's library ($fill) fails; nothing is pushed" >&2; good=0; }
    rm -rf "$ws.mac" "$ws.fill"
    [ $good = 1 ] || exit 1
    tested=$now; commit=$(git -C "$root" rev-parse HEAD)
    git -C "$root" push -q origin HEAD:main && { echo "push: pushed"; exit 0; }
    echo "push: main has moved; again (try $try)"
done
echo "push: main moved every time; nothing is pushed" >&2
exit 1
