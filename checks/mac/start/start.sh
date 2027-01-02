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
# The person: a runner has no Touch ID, so macOS asks for the account's password. This machine is this job's alone and is thrown away after it: its account gets a
# password made here and said nowhere.
PW=$(openssl rand -hex 8); sudo dscl . -passwd "/Users/$(id -un)" "$PW" && echo "the account has a password of this run"
asked=0
person() { if ./ax asked "${1:-8}"; then asked=$((asked+1)); sleep 0.8; ./ax write 0 "$PW" > /dev/null; sleep 0.4; ./ax key 0 return; sleep 1.5; if ./ax asked 0.5; then echo "WRONG it asks still"; bad=1; pic person; fi; else echo "nobody is asked"; ./ax owners; fi; }
K=$HOME/keys; mkdir -p "$K/one" "$K/two" "$K/backup"; V="blood test one" U=ada@mail.example; folder="$HOME/Library/Application Support/$N"
key() { ./ax key "$pid" "$1"; sleep "${2:-0.8}"; }
panel() { sleep 2; key cmd+shift+g 1.2; ./ax write "$pid" "$1" > /dev/null; sleep 0.8; key return 1.2; [ -z "${2:-}" ] || pic "$2"; key return 1.5; }
file() { for i in $(seq 40); do f=$(ls "$1" | head -1); [ -z "$f" ] || break; sleep 0.25; done; yes "a file came into $(basename "$1"): ${f:-none}" '[ -n "$f" ]'; [ -n "$f" ] || { tree; pic no-file; exit 1; }; }
press "Add vault"; press "This computer and a picture key*"; press Continue
type "Vault name" "$V"; type "Vault name again" "$V"; pic name; press "Create vault"; person
see 60 "picture 3"; press "Dunes picture 3"; see 120 "Save to Files"; pic key
press "Save to Files"; panel "$K/one" save-panel; file "$K/one"
press "Save a second copy"; panel "$K/two"; file "$K/two"; press Next
see 10 "Choose image"; press "Choose image"; panel "$K/two/$f"; see 90 "Back up your vault"; pic backup
press "Save a backup…"; panel "$K/backup"; file "$K/backup"; see 60 "Not now" "Got it"; press "Not now"; see 10 Passwords; tree; pic open
echo "== a made-up vault is there"; ls -lR "$folder" "$HOME/Library/Group Containers"/*blood* 2>&1 | head -40
yes "no crash report" '! ls "$HOME"/Library/Logs/DiagnosticReports/vulti* > /dev/null 2>&1'
exit $bad
