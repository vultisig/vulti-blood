#!/bin/sh
# gate.sh VULTI_UI NEW_FOLDER      for blood/ui_app/slow.sh's part `asks`: two devices of ours that open and lock in turn, by iroh's relay alone, ask each other for a
# code, and each ask comes up on the other one exactly once (in_turn.py; four rounds, two and a half minutes, and two more at rest, three and a half).
# The last line says what came of it. 0: ok. 1: it failed. 3: NOT RUN, with the reason, and that is not green.
# It wants a network and a mount namespace of its own, so root: as root, or by `sudo` where that asks for nothing. The relay is the project's own program, for the test
# alone: IROH_RELAY names one that is here, else it is fetched once by the SHA-256 below into ${VT:-~/.cache/vb-gate}/iroh-relay; VB_NO_FETCH=1: never fetched.
set -u
URL=https://github.com/n0-computer/iroh/releases/download/v1.7.0/iroh-relay-v1.7.0-x86_64-unknown-linux-musl.tar.gz
SUM=5bae9cb4a5cc08a727d2dc8cb1572908daf1311db60daff863b60cb021f53704
here=$(cd "$(dirname "$0")" && pwd); ui=$(cd "$(dirname "$1")" && pwd)/$(basename "$1"); mkdir -p "$2"; w=$(cd "$2" && pwd)
not() { echo "asks: NOT RUN: $*"; exit 3; }
as=; [ "$(id -u)" = 0 ] || { as='sudo -n'; sudo -n true 2> /dev/null || not "it needs root"; }
[ "$(uname -sm)" = "Linux x86_64" ] || not "the relay's program is for Linux x86-64"
for t in python3 openssl unshare mount curl; do command -v $t > /dev/null || not "no $t here"; done
$as unshare -m -n true 2> /dev/null || not "no namespaces here"
if [ -z "${IROH_RELAY:-}" ]; then
    d=${VT:-$HOME/.cache/vb-gate}/iroh-relay; mkdir -p "$d"; IROH_RELAY=$d/$SUM/iroh-relay
    if [ ! -x "$IROH_RELAY" ]; then
        [ -z "${VB_NO_FETCH:-}" ] || not "no relay here, and VB_NO_FETCH says not to fetch it"
        curl -fsSL --retry 4 --proto '=https' -o "$d/part" "$URL" || not "the relay could not be fetched"
        # Another file under that address is no reason to go on without a word: that is red.
        echo "$SUM  $d/part" | sha256sum -c --quiet || { rm -f "$d/part"; echo "asks: FAILED: the relay's file is not the one of the SHA-256"; exit 1; }
        rm -rf "$d/new"; mkdir "$d/new"; tar xzf "$d/part" -C "$d/new" && mv "$d/new" "$d/$SUM"; rm -f "$d/part"
    fi
fi
[ -x "$IROH_RELAY" ] || not "no relay at $IROH_RELAY"
mkdir "$w/base"; "$ui" walk "$w/base" "$here/../../../../blood/ui_app/scripts/create.txt" > "$w/base.txt" 2>&1 || { grep -v '^ok' "$w/base.txt" | tail -5; echo "asks: FAILED: no vault was made"; exit 1; }
# The relays 150 ms away, each way: without that a new session often stands before the ask that comes right after a lock, and a copy of the app that does not send a
# waiting code with a new session passed here, on GitHub (run 52953108067). With it that copy is red at every ask right after a lock.
# As root its files are root's: they go back to whoever called.
# Then a second time as `window`: both asleep until something rings, as the app is for a person, one locked and at rest for a while, and its Get asks. On the build of 4447
# neither of these two asks came; the first run was green on it, for a walk looks again and again by itself. HOW and MOMENTS, if they are said: that one alone.
run() {
    $as env DELAY="${DELAY:-150}" MOMENTS="$3" timeout "${MOST:-600}" "$here/pair.sh" "$IROH_RELAY" python3 -I "$here/in_turn.py" "$ui" "$w/base" - "$w/$1" i "$2" $4 > "$w/$1.txt" 2>&1; r=$?
    [ -z "$as" ] || $as chown -R "$(id -u):$(id -g)" "$w"
    cat "$w/$1.txt"
    [ $r = 0 ] && tail -1 "$w/$1.txt" | grep -q '^in_turn: ok, ' || { echo "asks: FAILED (exit $r)"; exit 1; }
}
if [ -n "${HOW:-}${MOMENTS:-}" ]; then run run "${ROUNDS:-4}" "${MOMENTS:-3:0,3:1,3:4}" "${HOW:-}"; exit 0; fi
run run "${ROUNDS:-4}" 3:0,3:1,3:4 ""
run rest 2 2:20,8:12 window
