#!/bin/bash
# accounts_many.sh PROGRAMS [MINUTES]      the first lines of accounts.sh over and over, with two new accounts every tenth time: one of them was once not as it should be on windows-11-arm.
# When that comes again: the rights that the file had, what Windows' own journal of the disk says was done to it and in what order, and what the second account is.
set -u; export MSYS2_ARG_CONV_EXCL='*'; p=$(cd "$1" && pwd) t=$(mktemp -d); N=VultiAccountsTest; Q="C:\\Users\\Public\\$N"; d=/c/vulti-accounts-test; D='C:\vulti-accounts-test'; end=$((SECONDS + ${2:-25} * 60)) n=0 bad=0
mkdir -p "$d"; cp "$p/keys-port.exe" "$p/as.exe" "$d/"; fsutil usn queryjournal C: > /dev/null 2>&1 || fsutil usn createjournal m=33554432 a=4194304 C:
as() { local u=$1; shift; "$d/as.exe" "vulti-$u" "$W" "$@" 2>&1 | tr -d '\r'; }; f() { local u=$1; shift; as "$u" "$D\\keys-port.exe" accounts $N "$@"; }; both() { printf '%s\n' "$@"; }
off() { net user vulti-a /delete; net user vulti-b /delete; } > /dev/null 2>&1
off; while [ $SECONDS -lt $end ]; do
    if [ $((n % 10)) = 0 ]; then off; W=Vb1x$RANDOM$RANDOM; net user vulti-a "$W" /add > /dev/null && net user vulti-b "$W" /add > /dev/null || { echo "no accounts could be made"; exit 1; }; A=$(f a me) B=$(f b me); fi
    n=$((n + 1)); rm -rf /c/Users/Public/$N; from=$(fsutil usn queryjournal C: | tr -d '\r' | sed -n 's/^Next Usn *: *//p')
    one=$(f a names . read people/$A.json write people/$A.json card names . names people read people/$A.json); icacls "$Q\\people" "$Q\\people\\$A.json" > "$t/rights" 2>&1
    two=$(f b read people/$A.json owner people/$A.json); three=$(f b write people/$A.json false remove people/$A.json write people/$B.json mine names people); four=$(f a read people/$A.json)
    [ "$one" = "$(both '' nothing written people $A.json "$A card")" ] && [ "$two" = "$(both "$A card" $A)" ] && [ "$three" = "$(both 'not written' 'not gone' written "$(both $A.json $B.json | sort | paste -sd' ')")" ] && [ "$four" = "$A card" ] && continue
    bad=$((bad + 1)); echo "FAIL round $n, accounts $A and $B, $(date +%T): 1: $(echo "$one" | paste -sd'|') 2: $(echo "$two" | paste -sd'|') 3: $(echo "$three" | paste -sd'|') 4: $(echo "$four" | paste -sd'|')"
    if [ $bad -le 5 ]; then tr -d '\r' < "$t/rights"; fsutil usn readjournal C: startusn=$from csv | tr -d '\r' | grep -aE "^Usn|people|$N|[0-9]+\.json" | cut -c1-400; as b 'C:\Windows\System32\cmd.exe' /c "whoami /groups /priv"; powershell -NoProfile -c 'Get-MpThreatDetection | Select -First 3 | Format-List'; fi
done
off; rm -rf /c/Users/Public/$N "$d" "$t"; echo "$n rounds, $bad not as they should be"; [ $n -gt 0 ] && [ $bad = 0 ]
