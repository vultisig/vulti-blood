#!/bin/sh
# push-hold.sh      a tree that push.sh holds (VB_HOLD) goes out by the word for it alone: the real function `out` of blood/ui_app/push.sh, on two repositories made here.
# No word, another tree's "go", and "no" push nothing; "go" pushes; after a try that was refused, a "no" that came meanwhile counts. Seconds; nothing leaves the machine.
set -eu
here=$(cd "$(dirname "$0")" && pwd); t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
sed -n '/^out() {$/,/^}$/p' "$here/../blood/ui_app/push.sh" > "$t/out"; grep -q 'push -q origin HEAD:main' "$t/out"
# Nothing else there pushes.
[ "$(grep -c 'push -q origin' "$here/../blood/ui_app/push.sh")" = 1 ] || { echo "push-hold: push.sh pushes somewhere else too" >&2; exit 1; }
export GIT_AUTHOR_NAME=x GIT_AUTHOR_EMAIL=x@x.invalid GIT_COMMITTER_NAME=x GIT_COMMITTER_EMAIL=x@x.invalid GIT_CONFIG_GLOBAL=/dev/null VB_HOLD="$t/hold" VB_HOLD_EACH=0.1
git init -q --bare "$t/main.git"; git init -q "$t/w"; root=$t/w; mkdir "$t/hold"
g() { git -C "$t/w" "$@"; }
g remote add origin "$t/main.git"; g commit -q --allow-empty -m one; g push -q origin HEAD:main; one=$(g rev-parse HEAD); g commit -q --allow-empty -m two; began=$(g rev-parse HEAD)
main() { git -C "$t/main.git" rev-parse main; }
# Runs `out` as push.sh does, beside this, and waits a little.
try() { (. "$t/out"; out) > "$t/said" 2>&1 & pid=$!; }
bad() { echo "push-hold: $*" >&2; kill $pid 2> /dev/null || :; exit 1; }
try; echo go > "$t/hold/$one"; echo go > "$t/hold/go"; sleep 0.6; kill -0 $pid 2> /dev/null || bad "it did not wait for its own word"
[ "$(main)" = "$one" ] || bad "another tree's word let it out"
echo no > "$t/hold/$began"; if wait $pid; then bad "no was taken for a yes"; fi
[ "$(main)" = "$one" ] || bad "no, and it went out"
# Main moves: the try is refused, and the word is asked again at the next.
echo go > "$t/hold/$began"; git clone -q "$t/main.git" "$t/o" 2> /dev/null; git -C "$t/o" checkout -q -B main origin/main; git -C "$t/o" commit -q --allow-empty -m other; git -C "$t/o" push -q origin HEAD:main; other=$(main)
try; if wait $pid; then bad "a push over another's commit went well"; fi
echo no > "$t/hold/$began"; g fetch -q origin; g merge -q -m m origin/main; try; if wait $pid; then bad "the word before the first try counted at the second"; fi
[ "$(main)" = "$other" ] || bad "it went out at the second try"
echo go > "$t/hold/$began"; try; wait $pid || bad "its own word did not let it out: $(cat "$t/said")"
[ "$(main)" = "$(g rev-parse HEAD)" ] || bad "it did not go out"
echo "push-hold: ok"
