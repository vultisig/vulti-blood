#!/bin/sh
# The notes editor in a window, on a Mac: notes_window.sh <output folder>. BLOOD_SRC is a clone of vultisig/blood at vulti/ui-secure.
# Opens the window, asks it what a screen reader asks (the terminal needs Accessibility), takes its picture and closes it.
set -eu
here=$(cd "$(dirname "$0")" && pwd); : "${BLOOD_SRC:?}"; BLOOD_SRC=$(cd "$BLOOD_SRC" && pwd)
mkdir -p "$1"; out=$(cd "$1" && pwd); work=$(mktemp -d); trap 'rm -rf "$work"; [ -z "${pid:-}" ] || kill "$pid" 2>/dev/null || :' EXIT
. "$here/workspace.sh"; notes_workspace "$work"
(cd "$work" && blood build notes.window.main --release -o "$out/notes")
swiftc -O "$here/notes_cost/notes_ax.swift" -o "$out/notes_ax"
"$out/notes" & pid=$!
sleep 3
code=0; "$out/notes_ax" "$pid" > "$out/ax.txt" 2>&1 || code=$?
cat "$out/ax.txt"
osascript -e "tell application \"System Events\" to set frontmost of (first process whose unix id is $pid) to true" || :
sleep 1; screencapture -x "$out/screen.png"
exit $code
