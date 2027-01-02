#!/bin/bash
# start.sh: the package as release/build.sh mac made it, its signature "-" and all: started as a person does it, and walked by the interface VoiceOver uses. A runner's macOS
# loads a library of no team (its SIP is said below); a person's does not, and there release/mac-sign.sh has signed it with a team's certificate.
set -u
S=$HOME/seen; rm -rf "$S"; mkdir -p "$S" "$HOME/r"; cd "$HOME/r"; here=$OLDPWD/mine/checks/mac/start; bad=0
yes() { if eval "$2"; then echo "ok    $1"; else echo "WRONG $1"; bad=1; fi; }
tar xf "$HOME/built.tar"; N="Vulti Upgrade Test"; A="$PWD/built/$N.app"
swiftc -O "$here/ax.swift" -o ax || exit 1; ./ax trust; csrutil status; echo "crash text in the package: $(grep -aoE '[a-z0-9_]\.blood:[0-9]' "$A/Contents/Frameworks/libvulti_blood.dylib" "$A/Contents/MacOS/vulti-blood" | wc -l)"
# A picture, small, in the log too: made-up words alone are in it.
pic() { screencapture -x "$S/$1.png" 2> /dev/null; sips -s format jpeg -s formatOptions 45 -Z 900 "$S/$1.png" --out "$S/$1.jpg" > /dev/null 2>&1; echo "PICTURE $1 $(base64 -i "$S/$1.jpg" | tr -d '\n')"; }
up() { pid=; open "$A"; for i in $(seq 100); do pid=$(pgrep -f "$A/Contents/MacOS/vulti-blood" | head -1); [ -z "$pid" ] || break; sleep 0.1; done; }
tree() { ./ax tree "$pid" | grep -v '^ *AX[A-Za-z]* $' | head -${1:-45}; }
press() { ./ax press "$pid" "$@" || { bad=1; tree; pic "no-$(echo "$1" | tr -cd a-zA-Z)"; exit 1; }; sleep 0.7; }
type() { ./ax type "$pid" "$@" || { bad=1; tree; pic "no-field"; exit 1; }; sleep 0.4; }
see() { ./ax wait "$pid" "$@" || { bad=1; tree; pic not-seen; exit 1; }; }
up; yes "it starts" '[ -n "$pid" ]'; see 20 "Welcome to Vulti"; pic welcome
press Continue; press Continue; see 10 "Add vault"; pic home
press "Add vault"; press "This computer and a picture key*"; press Continue; type "Vault name" "blood test one"; type "Vault name again" "blood test one"; press "Create vault"
yes "a vault asks for the person: the account's password, here where no Touch ID is" './ax asked 20'; ./ax key 0 escape; sleep 1; tree; pic cancelled; kill -9 "$pid"
echo "== started and killed, by turns"; good=0
for i in $(seq 20); do up; if ./ax wait "$pid" 20 Continue "Add vault" Unlock > w.txt; then good=$((good+1)); fi; kill -9 "$pid"; while kill -0 "$pid" 2> /dev/null; do sleep 0.1; done; done; echo "starts with a page: $good of 20"; yes "each of them" '[ $good = 20 ]'
yes "no crash report" '! ls "$HOME"/Library/Logs/DiagnosticReports/vulti* > /dev/null 2>&1'
exit $bad
