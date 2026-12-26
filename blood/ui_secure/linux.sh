#!/bin/sh
# What of the secure pieces can be shown without a Mac:
#   linux.sh trap    a Blood program that traps, ends or is killed after a copy leaves an empty
#                    clipboard (a file stands for it); without the guard the copy stays
#   linux.sh probe   checks the probe and compiles it for macos-arm64, up to Apple's compiler
#   linux.sh cost    size of a small stripped program and time a key, with a plain and a secure field
#   linux.sh broken  wrong copies of the toolkit, which its tests must notice (some minutes)
# BLOOD_SRC is a clone of vultisig/blood at vulti/ui-secure; the first `blood` in PATH is the fork.
set -eu
here=$(cd "$(dirname "$0")" && pwd); : "${BLOOD_SRC:?a clone of vultisig/blood at vulti/ui-secure}"
BLOOD_SRC=$(cd "$BLOOD_SRC" && pwd)
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
case "${1:-}" in
trap)
    cp -R "$here/trap" "$work/trap"; cp "$BLOOD_SRC/pkg/ui/ui_secret.h" "$work/trap/"
    (cd "$work/trap" && blood build uitrap.main -o "$work/uitrap")
    export UITRAP_CLIP=$work/clip; bad=0
    try() { # name, expected exit code, expected text half a second later
        echo old > "$UITRAP_CLIP"
        if [ "$1" = killed ]; then
            UITRAP_HOW=stay "$work/uitrap" & p=$!; sleep 0.3; grep -q test-value "$UITRAP_CLIP" || { echo "killed: nothing was copied"; bad=1; }
            kill -9 $p; code=0; wait $p 2>/dev/null || code=$?
        else code=0; UITRAP_HOW=$1 "$work/uitrap" 2>/dev/null || code=$?; fi
        sleep 0.5; left=gone; grep -q test-value "$UITRAP_CLIP" && left=there
        if [ "$code" = "$2" ] && [ $left = "$3" ]; then r=PASS; else r=FAIL; bad=1; fi
        echo "$r $1${UITRAP_NO_GUARD:+, no guard}: exit $code, the copy is $left"
    }
    try trap 101 gone; try return 0 gone; try killed 137 gone
    UITRAP_NO_GUARD=1; export UITRAP_NO_GUARD; try trap 101 there
    exit $bad ;;
probe)
    . "$here/workspace.sh"; probe_workspace "$work"
    cd "$work" && blood check uisec && blood build uisec.main --release --target macos-arm64 --emit ir -o "$work/ir"
    mkdir "$work/obj"
    for f in "$work"/ir/*.ll; do clang --target=arm64-apple-macos15.0 -w -c -x ir "$f" -o "$work/obj/$(basename "$f").o"; done
    echo "probe: $(ls "$work/obj" | wc -l) objects for arm64 macOS; Apple's compiler has the Objective-C and the link left" ;;
cost)
    . "$here/workspace.sh"; probe_workspace "$work"; cd "$work"
    for p in ${COST_OF:-plain secret}; do
        blood build cost.$p.main --release -o "$work/$p" >/dev/null; strip "$work/$p"
        echo "$p: $(wc -c < "$work/$p") bytes stripped"
        for i in 1 2 3; do echo "   $(COST_TIME=1 "$work/$p")"; done
    done ;;
broken) exec "$here/broken.sh" ;;
*) sed -n '2,9p' "$0"; exit 2 ;;
esac
