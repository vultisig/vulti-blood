#!/bin/sh
# The Mac agent's scripts of the Swift app (reports/handoff/mac/first-build-probe-3/scripts),
# with the current setup and Settings paths, on test vaults of their own.
#   walk.sh <vulti-ui> <folder>     logs in <folder>/log; about a minute and a half on 4 cores,
#                                   nearly all of it one key hidden in a picture
# The vault is made once and copied, so that the scenarios run beside one another.
set -eu
app=$(cd "$(dirname "$1")" && pwd)/$(basename "$1"); here=$(cd "$(dirname "$0")" && pwd)
R=$here/../../reports/handoff/mac/first-build-probe-3/scripts
mkdir -p "$2/log"; cd "$2"
[ ! -e base ] || { echo "walk: $2 has a walk in it already" >&2; exit 1; }
mkdir base
"$app" plain base/42-totp.png
run() { d=$1; shift; for s in "$@"; do "$app" walk "$d" "$s" > "log/$(basename "$s" .txt).txt" 2>&1 || true; done; }
# One with a code too, as every vault on one device had it before: what opens with a code is walked there.
# It ends where the first backup would be tried with the picture alone, which is not enough for this one.
mkdir coded; awk -F'\t' '$0 == "press\tSave to Files" {print "withcode\ttest phrase nine lamps\t/x/code.png"} $0 == "press\tSave a backup…" {print "press\tLock\nwait\tlocked\t5\nend"; exit} {print}' "$here/scripts/create.txt" > create-coded.txt
run coded create-coded.txt & z=$!
run base "$here/scripts/create.txt"
for d in main reopen wrong; do cp -R base $d; done
mkdir none
# Not "press Unlock": a device with no vault has no such button, in the Swift app either (RootView.swift 883).
grep -v '^press	Unlock$' "$R/novault.txt" > novault.txt
# again.txt starts where one login is there: login.txt up to its first save.
sed '/^compare/q' "$R/login.txt" > first.txt
run main "$R/login.txt" "$R/items.txt" "$R/get.txt" "$here/scripts/got.txt" "$R/edit.txt" "$R/look.txt" "$R/decoy.txt" & a=$!
# Delete now lives under Devices and activity.
awk '{print} $0 == "nav\tsettings" {print "press\tDevices and activity"}' "$R/delete.txt" > delete.txt
run reopen first.txt "$R/again.txt" delete.txt & b=$!
run wrong "$R/wrong.txt" & c=$!
wait $z; run coded "$here/scripts/open-with-code.txt" & e=$!
run none novault.txt
wait $a; wait $b; wait $c; wait $e
echo "$(cat log/*.txt | grep -c '^ok  ') lines went well, $(cat log/*.txt | grep -c '^FAIL') did not:"
grep -H '^FAIL' log/*.txt | sed 's/^log\///' || true
! grep -l 'blood trap' log/*.txt
