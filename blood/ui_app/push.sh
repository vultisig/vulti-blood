#!/bin/sh
# The one way to push a change of this folder: what is pushed is what was tested, on top of what is on main now.
#   push.sh <a workspace of its own; it is made anew>
# Rebases the commits of this checkout on origin/main, builds the program, for this system and for a Mac (a check alone misses what only a build
# refuses), runs the fast tests, and pushes to main if all of them pass and main has not moved; else it starts again.
# Never forces. The slow tests are test.sh's.
set -eu
here=$(cd "$(dirname "$0")" && pwd); ws=${1:?the workspace to make}
root=$(git -C "$here" rev-parse --show-toplevel)
[ -z "$(git -C "$root" status --porcelain --untracked-files=no)" ] || { echo "push: commit or put aside what is changed first" >&2; exit 2; }
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
export GIT_COMMITTER_NAME=vulti-admin GIT_COMMITTER_EMAIL=32980929+vulti-admin@users.noreply.github.com
tested=
for _ in 1 2 3 4 5; do
    git -C "$root" fetch -q origin main || { echo "push: no answer from GitHub" >&2; exit 1; }
    git -C "$root" rebase origin/main || { echo "push: a conflict to mend" >&2; exit 1; }
    rm -rf "$ws"; "$here/workspace.sh" "$ws"
    # Most of what lands on main is not in the program. The same files as were tested: that test stands.
    now=$(cd "$ws" && find . -type f | LC_ALL=C sort | xargs sha256sum | sha256sum)
    if [ "$now" = "$tested" ]; then echo "push: the files are those that were tested"; git -C "$root" push origin HEAD:main && exit 0; continue; fi
    (cd "$ws" && blood build app.main -o "$ws/built") || { echo "push: it does not build; nothing is pushed" >&2; exit 1; }
    # What only a Mac links is compiled too, up to Apple's linker: nothing else here would notice a mistake in it.
    rm -rf "$ws.mac"; VB_FOR=macos "$here/workspace.sh" "$ws.mac"
    (cd "$ws.mac" && blood build app.main --target macos-arm64 --emit ir -o "$ws.mac/ir") || { echo "push: the Mac's part does not compile; nothing is pushed" >&2; exit 1; }
    rm -rf "$ws.mac"
    (cd "$ws" && blood test app --skip-tag slow < /dev/null) || { echo "push: not all green; nothing is pushed" >&2; exit 1; }
    tested=$now
    git -C "$root" push origin HEAD:main && exit 0
    echo "push: main has moved; again"
done
exit 1
