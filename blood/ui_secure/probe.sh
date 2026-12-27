#!/bin/sh
# The secure pieces in a real window. Apple silicon, Xcode's command line tools. No network.
#   probe.sh build   builds the probe and two helpers into target/ui-secure
#   probe.sh check   works it by script and says PASS or FAIL for each point (about 40 seconds; the window
#                    comes to the front; leave the keyboard alone). Needs Accessibility for the terminal.
#   probe.sh look    opens it for a person, for ten minutes at most
# BLOOD_SRC is a clone of vultisig/blood at vulti/ui-secure; `blood` is the fork, BLOOD_STD_STORE its
# store built from that same clone. Copies go to a private pasteboard, never to yours.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); out=$root/target/ui-secure
board=vulti-ui-secure-probe
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_UI_TEST_PASTEBOARD=$board
mkdir -p "$out"

build() {
    : "${BLOOD_SRC:?a clone of vultisig/blood at vulti/ui-secure}"; BLOOD_SRC=$(cd "$BLOOD_SRC" && pwd)
    . "$here/workspace.sh"
    rm -rf "$out/ws"; mkdir "$out/ws"; probe_workspace "$out/ws"
    (cd "$out/ws" && blood check uisec && blood build uisec.main --release -o "$out/uisec")
    clang -std=c23 -fobjc-arc -framework AppKit -framework Carbon "$here/probe/mac/look.m" -o "$out/look"
    swiftc -O "$here/../ui_scout/native_in_blood/ax.swift" -o "$out/ax"
    ls -l "$out/uisec"
}

pid=; bad=0
stop() { [ -z "$pid" ] || kill "$pid" 2>/dev/null || true; pid=; rm -f "$out/in"; }
trap stop EXIT; trap 'exit 1' INT TERM HUP PIPE
start() {
    rm -f "$out/in"; mkfifo "$out/in"
    UISEC_HOOKS=1 UISEC_LIMIT=60 "$out/uisec" < "$out/in" > "$out/log" 2>&1 & pid=$!
    exec 3> "$out/in"; sleep 2
}
do_() { echo "$*" >&3; sleep 0.5; }
last() { tail -1 "$out/log"; }
tree() { "$out/ax" "$pid" tree 2>&1; }
want() { # what, pattern, text
    if printf '%s\n' "$3" | grep -Eq "$2"; then echo "PASS $1"; else bad=1; echo "FAIL $1: wanted /$2/, got:"; printf '%s\n' "$3" | head -30 | sed 's/^/     /'; fi
}
wantnot() { if printf '%s\n' "$3" | grep -Eq "$2"; then bad=1; echo "FAIL $1: found /$2/"; else echo "PASS $1"; fi; }
holds() { want "$1" "holds $2 characters, $3 bytes" "$(tree)"; }

check() {
    [ -x "$out/uisec" ] || { echo "run: probe.sh build" >&2; exit 1; }
    want "no other program holds secure input before the start" 'off' "$("$out/look" secure)"
    start
    # 16 random letters. The program is told them masked, and types them itself.
    mask=$(perl -e 'open R,"/dev/urandom"; read R,$b,16; printf "%02x", (97+ord($_)%26)^0x55 for split //,$b')
    do_ mask "$mask"; do_ scan; want "nothing of the secret before it is typed" 'UTF-8 0, UTF-16 0' "$(last)"

    do_ tab; do_ type sam; do_ state; want "a plain field leaves secure input off" 'input off, key window yes' "$(last)"
    do_ tab; do_ state; want "the secure field turns it on" 'input ON, key window yes' "$(last)"
    want "other programs see it" 'ON' "$("$out/look" secure)"
    do_ secret; holds "typed letters arrive" 16 16
    t=$(tree); want "a secure text field in the tree, with its name" 'AXSecureTextField.*Password' "$t"
    do_ scan; want "one copy in memory while it is held" 'UTF-8 9, UTF-16 0' "$(last)"
    do_ left; do_ delete; holds "an arrow and a deletion" 15 15
    do_ accent; echo "     (next: an accent by a dead key; needs a layout with one on Option+E, as ABC has)"
    holds "a dead key and a letter make one character" 16 17
    do_ other; do_ state; want "another window: secure input off" 'input off' "$(last)"
    do_ back; do_ state; want "back again: on" 'input ON' "$(last)"
    do_ tab; do_ state; want "leaving the field: off" 'input off' "$(last)"

    do_ cmd 4; do_ scan; want "a lock leaves nothing in memory" 'UTF-8 0, UTF-16 0' "$(last)"
    holds "a lock empties the field" 0 0
    "$out/ax" "$pid" focus:AXSecureTextField >/dev/null; sleep 0.5; do_ secret; do_ cmd 1
    t=$(tree); want "a shown secret is read as its label" 'Your password' "$t"
    "$out/ax" "$pid" "shot:$out/shown.png" >/dev/null 2>&1 || true
    do_ scan; want "shown: still the one copy" 'UTF-8 9, UTF-16 0' "$(last)"
    do_ cmd 1; do_ scan; want "hidden: still the one copy" 'UTF-8 9, UTF-16 0' "$(last)"

    "$out/ax" "$pid" focus:AXSecureTextField >/dev/null; sleep 0.5; do_ cmd 7
    "$out/ax" "$pid" "shot:$out/revealed.png" >/dev/null 2>&1 || true
    do_ state; want "revealed in the field: secure input stays on" 'input ON' "$(last)"
    want "revealed: still a secure field" 'AXSecureTextField.*Password' "$(tree)"
    do_ scan; want "revealed: still the one copy" 'UTF-8 9, UTF-16 0' "$(last)"
    do_ type x; holds "typing goes on while revealed" 17 17
    do_ delete; do_ cmd 7; do_ scan; want "dots again: still the one copy" 'UTF-8 9, UTF-16 0' "$(last)"

    # Several lines: the text in two rows, the caret moved by row, all of it still in one place.
    do_ cmd 8; "$out/ax" "$pid" focus:AXSecureTextField >/dev/null; sleep 0.5; do_ enter; do_ type ab; do_ up
    holds "Enter breaks the line in the editor" 19 19
    do_ state; want "the editor: secure input on" 'input ON' "$(last)"
    want "the editor: a secure field, no text in the tree" 'AXSecureTextField.*Password' "$(tree)"
    "$out/ax" "$pid" "shot:$out/editor.png" >/dev/null 2>&1 || true
    do_ scan; want "the editor: still the one copy" 'UTF-8 9, UTF-16 0' "$(last)"
    do_ cmd a; do_ delete; do_ cmd 8; "$out/ax" "$pid" focus:AXSecureTextField >/dev/null; sleep 0.5; do_ secret; holds "back in the field of one line" 16 16

    # The same word in a plain field, for the kerning: the two must look alike.
    "$out/ax" "$pid" focus:AXTextField >/dev/null; sleep 0.5; do_ cmd a; do_ type AVATARToWaYe
    do_ tab; do_ cmd a; do_ type AVATARToWaYe; do_ cmd 7
    "$out/ax" "$pid" "shot:$out/kerning.png" >/dev/null 2>&1 || true
    do_ cmd 7; do_ cmd a; do_ delete; do_ secret; holds "the test text is back" 16 16

    # One key is taken for each turn of the loop: what a program's fast typing costs.
    "$out/ax" "$pid" focus:AXTextField >/dev/null; sleep 0.5; do_ flood; sleep 3; echo "     $(last)"; want "300 letters at once arrive, and the Tab behind them" 'flood: 300 letters in' "$(last)"
    want "all 300 are there" '(^|[^x])x{150}x{150}([^x]|$)' "$(tree)"

    # A Tab and the text in one go, as a password manager types them: all in the queue before the first is handled.
    "$out/ax" "$pid" focus:AXTextField >/dev/null; sleep 0.5; do_ cmd a; do_ delete; do_ burst; holds "typed right behind a Tab" 16 16
    do_ scan; want "typed right behind a Tab: the one copy" 'UTF-8 9, UTF-16 0' "$(last)"

    # From a program that types for the person: the text in the event, the key code always 0.
    do_ cmd a; do_ delete; do_ foreign; holds "typed by a program, with no key codes" 16 16
    do_ scan; want "typed by a program: the one copy" 'UTF-8 9, UTF-16 0' "$(last)"

    do_ cmd 2; b=$("$out/look" board $board)
    want "the copy is there, whole" 'board: 16 characters' "$b"
    want "it is concealed, transient and marked" 'ConcealedType.*TransientType.*MARK' "$b"
    sleep 4; want "it is gone after its time" 'board: 0 characters' "$("$out/look" board $board)"
    do_ cmd 2; "$out/look" put $board; sleep 4.5
    want "something copied since is left alone" 'board: 4 characters' "$("$out/look" board $board)"
    do_ cmd 2; do_ cmd 3; want "cleared on demand" 'board: 0 characters' "$("$out/look" board $board)"

    # The trap: with the field in focus and a copy on the pasteboard.
    "$out/ax" "$pid" focus:AXSecureTextField >/dev/null; sleep 0.5
    do_ state; want "before the trap: secure input on" 'ON' "$(last)"
    do_ cmd 2; want "before the trap: a copy" 'board: 16' "$("$out/look" board $board)"
    echo "cmd 5" >&3; code=0; wait "$pid" || code=$?; pid=
    want "the trap ends the program" '^101$' "$code"
    sleep 0.7
    want "after the trap: no copy" 'board: 0 characters' "$("$out/look" board $board)"
    want "after the trap: secure input off" 'off' "$("$out/look" secure)"
    sleep 1; want "no guard process is left" '^0$' "$(pgrep -f "$out/uisec" | wc -l | tr -d ' ')"
    [ $bad = 0 ] && echo "all passed" || { echo "SOMETHING FAILED; the program's own words: $out/log"; exit 1; }
}

case "${1:-}" in
build) build ;;
check) check ;;
look) UISEC_LIMIT=600 "$out/uisec" ;;
*) sed -n '2,9p' "$0"; exit 2 ;;
esac
