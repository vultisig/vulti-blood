#!/bin/sh
# build.sh COMMIT PROGRAM [WORK]     the Linux app of COMMIT as a test build whose walk waits as the window does, for far.py: that commit's own files, with
# paced.patch laid over them where the tree has no paced.blood of its own. Nothing else is changed. The compiler and the toolkit's clone come from the
# environment, as for linux/ui_shell/workspace.sh. WORK (a new folder) is taken away at the end.
set -eu
here=$(cd "$(dirname "$0")" && pwd); commit=$(git -C "$here" rev-parse --verify "$1^{commit}"); out=$(realpath -m "$2"); work=$(realpath -m "${3:-$out.work}")
test ! -e "$work" || { echo "$work is there" >&2; exit 1; }
mkdir -p "$work"; trap 'git -C "$here" worktree remove --force "$work/tree"; rm -rf "$work"' EXIT
git -C "$here" worktree add -q --detach "$work/tree" "$commit"
if test -e "$work/tree/blood/ui_app/paced.blood"; then echo "$commit has its own paced.blood"; else patch -s -p1 -d "$work/tree" < "$here/paced.patch"; fi
sh "$work/tree/linux/ui_shell/workspace.sh" "$work/ws" > "$work/ws.log" 2>&1 || { tail -5 "$work/ws.log" >&2; exit 1; }
# PATCHES: files laid over the made workspace, for a driver that needs more of the walk (checks/net/members/follow.patch, checks/upgrade/got.patch).
for p in ${PATCHES:-}; do if grep -q '^--- a/' "$p"; then patch -s -p1 -d "$work/ws/app" < "$p"; else patch -s -p0 -d "$work/ws" < "$p"; fi; done
cd "$work/ws"; blood check app; blood build --release app.main -o "$out"
echo "$commit $(sha256sum "$out" | cut -c1-64) $(wc -c < "$out")" | tee "$out.txt"
