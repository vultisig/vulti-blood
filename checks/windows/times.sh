#!/bin/bash
# times.sh PROGRAMS      the times of the app's files on a real NTFS, as whoever has the disk reads them: made, read and changed are one time on all the slots, their folder
# and the files beside them (blood/ui_app/core/places.blood, BESIDE), after an unlock and after a save, of the vault and of its decoy (any other name, the same picture).
# What NTFS keeps besides, and no program evens out, is in reports/production/windows.md. In Git Bash; under Wine (WINE=its script) it only shows that the scripts run.
set -u; here=$(cd "$(dirname "$0")" && pwd) root=$(cd "$(dirname "$0")/../.." && pwd) p=$(cd "$1" && pwd) t=$(mktemp -d) v=; v=$t/v; mkdir "$v"
if [ -n "${WINE:-}" ]; then X=("$WINE"); m() { echo "Z:$1"; }; else X=(); m() { cygpath -m "$1"; }; fi
is() { if [ "$3" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1: \"${3:0:900}\", not \"$2\""; fi | tee -a "$t/lines"; }
walk() { printf "$2" > "$t/$1.txt"; timeout 90 ${X[@]+"${X[@]}"} "$p/vulti.exe" walk "$(m "$v")" "$(m "$t/$1.txt")" 2>&1 | tr -d '\r' > "$t/$1"; grep -q '^FAIL' "$t/$1" && grep -m2 '^FAIL' "$t/$1" | cut -c1-200; grep -c '^ok   wait unlocked' "$t/$1"; }
# Where Windows keeps the time of the last access: the locked page looks at what opens the vault, in roster.json and, if it is there, alone.bin, whichever name was open. Those
# two alone, or roster.json alone, may have been read after the one time, and only after a lock. The end of a walk is one too, since a vault that is open when the app ends is
# locked first (`App.end_open`). The two may stand under one time or under two, in either order.
locked() { awk '{ x = $0; if (sub(/^[23] times: [0-9]+ ms: /, "", x)) { gsub(/; [0-9]+ ms: /, ", ", x); r = "roster.json LastAccess"; a = "alone.bin LastAccess"; if (x == r || x == r ", " a || x == a ", " r) { print "one time"; next } } print }'; }
names=$(sed -n 's/^pub const BESIDE: \[str; [0-9]*\] = \[\(.*\)\]$/\1/p' "$root/blood/ui_app/core/places.blood" | tr -d '" ' | tr '/' '\\'); [ -n "$names" ] || { echo "places.blood has no BESIDE as it was"; exit 1; }
times() { if [ -n "${WINE:-}" ]; then echo "one time"; else powershell -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$here/times.ps1")" "$(cygpath -w "$v")" "$names" 2>> "$t/count" | tr -d '\r'; fi; }
open() { echo "wait\tlocked\t8\npress\tUnlock\nwait\tkeyopen\t3\ndrop\tpicture.png\nwait\temergencyopen\t20\ntype\tVault name\t$1\npress\tOpen\nwait\tunlocked\t10\n"; }
save='nav\tadd\ntype\t#0\tlocalhost\ntype\t#1\tada@mail.example\ntype\t#2\tTest-1!amber lamp\npress\tSave\nwaitentries\t1\t8\nwaitquick\t10\n'
r='roster.json LastAccess' a='alone.bin LastAccess'; for x in "one time" "2 times: 7 ms: $r" "2 times: 7 ms: $r, $a" "3 times: 8 ms: $a; 7 ms: $r"; do is "after a lock, allowed: $x" "one time" "$(echo "$x" | locked)"; done
for x in "2 times: 7 ms: $a" "2 times: -7 ms: $r" "2 times: 7 ms: $r, main.log LastAccess" "3 times: 7 ms: $r; 8 ms: alone.bin LastWrite" "2 times: 7 ms: roster.json Creation, $r" "4 times: 7 ms: $r; 8 ms: $a; 9 ms: slots LastAccess"; do is "after a lock, not allowed: $x" "$x" "$(echo "$x" | locked)"; done
walk make "$(sed 's/%/%%/g' "$root/blood/ui_app/scripts/create.txt")
end
" > "$t/made"; is "a vault" yes "$([ -s "$v/main/vault.bin" ] && ! grep -q '^FAIL' "$t/make" && echo yes)"
for who in 'the vault:blood test one' 'its decoy:another name'; do n=${who#*:} w=${who%%:*}; k=${w##* }
    is "$w opens" 1 "$(walk open-$k "$(open "$n")sleep\t2\nend\n")"; is "$w opened: one time" "one time" "$(times | locked)"
    is "$w opens and a login is saved" 1 "$(walk save-$k "$(open "$n")${save}press\tLock\nwait\tlocked\t5\nend\n")"; is "$w saved: one time" "one time" "$(times | locked)"
    is "$w opens once more" 1 "$(walk again-$k "$(open "$n")sleep\t2\nend\n")"; is "$w opened after a save: one time" "one time" "$(times | locked)"
done
if [ -z "${WINE:-}" ]; then powershell -NoProfile -c "(Get-Item '$(cygpath -w "$v/main/main.log")').LastAccessTimeUtc = [DateTime]::UtcNow"; is "the control: one more file that was read is seen" yes "$(times | locked | grep -q 'main\.log LastAccess' && echo yes)"; s=$(ls "$v/slots" | head -1); powershell -NoProfile -c "(Get-Item '$(cygpath -w "$v/slots/$s")').CreationTimeUtc = [DateTime]::UtcNow"; is "the control: one slot made at another time is seen" yes "$(times | grep -q "slot ${s:0:4} Creation" && echo yes)"; tail -1 "$t/count" | tr -d '\r'; fi
good=$(grep -c '^ok ' "$t/lines") bad=$(grep -c '^FAIL' "$t/lines"); rm -rf "$t"; echo "$good good, $bad bad"; [ "$bad" = 0 ]
