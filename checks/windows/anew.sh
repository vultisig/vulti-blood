#!/bin/bash
# anew.sh PROGRAMS      the main vault's file is open in another program that shares it with nobody (hold.exe), as a scanner or a backup has it: what the app says at the
# first start and at the second, and what "Start anew on this device" then does: Windows moves no folder with an open file in it. All goes aside, or nothing does. Three
# times: the file is held on; it is let go while the page is up; it is let go and one of the slots is held instead, so that what went before must come back.
# In Git Bash; on Linux with WINE=the script that starts Wine, which moves a folder with an open file in it: there only the second says something.
set -u; here=$(cd "$(dirname "$0")" && pwd) root=$(cd "$(dirname "$0")/../.." && pwd) p=$(cd "$1" && pwd) t=$(mktemp -d) h=
if [ -n "${WINE:-}" ]; then X=("$WINE"); m() { echo "Z:$1"; }; else X=(); m() { cygpath -m "$1"; }; fi
is() { if [ "$3" = "$2" ]; then echo "ok   $c$1"; else echo "FAIL $c$1: \"${3:0:400}\", not \"$2\""; fi | tee -a "$t/lines"; }
walk() { printf "$2" > "$v.$1.txt"; timeout 90 ${X[@]+"${X[@]}"} "$p/vulti.exe" walk "$(m "$v")" "$(m "$v.$1.txt")" 2>&1 | tr -d '\r' > "$v.$1"; grep -q 'screen ' "$v.$1" || echo "     $1 said nothing of its screen: $(head -c 300 "$v.$1")"; }
# What the screen has at the end: from the last `state` on, for a script's own words are said too.
says() { tac "$v.$1" | sed '/screen /q' | grep -qF "$2" && echo yes || echo no; }
# held: the walk stands at its `hold`, with the page up.
held() { for _ in $(seq 300); do [ -e "$v/held" ] && return; sleep 0.1; done; echo "     the walk did not come to its hold"; }
opens() { grep -q '^ok   wait unlocked' "$v.$1" && echo yes || echo "no: $(grep -a -m1 '^FAIL' "$v.$1" | head -c 200)"; }
hold() { ${X[@]+"${X[@]}"} "$p/hold.exe" "$(m "$1")" > "$t/hold" 2>&1 & h=$!; for _ in $(seq 60); do grep -q . "$t/hold" && break; sleep 0.1; done; tr -d '\r' < "$t/hold"; }
free() { if [ -n "${WINE:-}" ]; then pkill -f "$p/hold.exe"; else taskkill //F //PID "$(cat /proc/$h/winpid)" > /dev/null 2>&1; fi; wait $h 2> /dev/null; h=; }
files() { (cd "$v" && find . -type f \( -path '*main/*' -o -path '*slots/*' \) ! -name '*.lock' ! -name unread | sort); }
sums() { (cd "$v" && find . -type f \( -path '*main/*' -o -path '*slots/*' \) ! -name '*.lock' ! -name unread -exec sha256sum {} + 2> /dev/null | cut -c1-64 | sort); }
aside() { (cd "$v" && ls -d before-* 2> /dev/null | paste -sd' '); }
LOOK='sleep\t2\nstate\ntree\nend\n' START='press\tStart anew on this device\nsleep\t0.5\ntype\tType START\tSTART\npress\tStart anew\nsleep\t3\nstate\ntree\nend\n'
OPEN='wait\tlocked\t8\npress\tUnlock\nwait\tkeyopen\t3\ndrop\tpicture.png\nwait\temergencyopen\t20\ntype\tVault name\tblood test one\npress\tOpen\nwait\tunlocked\t10\nstate\nend\n'
W="This vault's file on this device can't be read" NOT='The old files could not all be moved out of the way' WAY='Start anew on this device'
c=; o=$t/o; v=$o; mkdir "$o"; walk make "$(sed 's/%/%%/g' "$root/blood/ui_app/scripts/create.txt")
state
end
"; is "a vault" yes "$([ -s "$v/main/vault.bin" ] && ! grep -q '^FAIL' "$v.make" && echo yes)"; [ -s "$v/main/vault.bin" ] || { tail -20 "$v.make"; exit 1; }
v=$t/copy; cp -r "$o" "$v"; walk open "$OPEN"; is "a copy of it opens with its picture" yes "$(opens open)"
v=$t/half; cp -r "$o" "$v"; mkdir "$v/before"; mv "$v/slots" "$v/before/"; walk open "$OPEN"; is "one whose slots lie aside does not (what this is about)" no "$(opens open | cut -c1-2)"
# up NAME: a copy whose page is up at its next start.
up() { v=$t/$1; cp -r "$o" "$v"; files > "$v.was"; sums > "$v.sums"; is "another program has the file" holds "$(hold "$v/main/vault.bin"; echo $h > "$t/pid")"; h=$(cat "$t/pid"); }
first() { walk one "$LOOK"; is "the first start says that it cannot be read, and offers nothing else" "yes no" "$(says one "$W") $(says one "$WAY")"; [ -e "$v/main/unread" ] && touch -d '5 minutes ago' "$v/main/unread"; }
stays() { is "nothing has moved, and no folder was left" "same -" "$(files | cmp -s - "$v.was" && echo same || files | comm -3 - "$v.was" | head -c 300) $(aside)-"; }
# Once nobody holds a file: before, it cannot be read here either.
whole() { is "every byte is what it was" same "$(sums | cmp -s - "$v.sums" && echo same || echo "$(sums | comm -3 - "$v.sums" | wc -l) differ")"; }
c="held on: "; up one; first; walk two "$LOOK"; is "the second start has the page with the way out" "yes yes" "$(says two "$W") $(says two "$WAY")"
walk three "sleep\t2\n$START"; is "it says that not all could be moved" yes "$(says three "$NOT")"; stays
walk four "$LOOK"; is "a new start offers no new vault" "yes no" "$(says four "$WAY") $(says four 'Add vault')"; free; sleep 1; whole
walk five "$LOOK"; is "once it is free the home is there again" "no yes no" "$(says five "$WAY") $(says five Unlock) $(says five 'Add vault')"; walk open "$OPEN"; is "and the old vault opens with its picture" yes "$(opens open)"
c="let go in time: "; up two; first; walk three "sleep\t2\nstate\nhold\t4\n$START" & w=$!; held; free; wait $w
is "all goes, and a new vault is offered" "no no yes" "$(says three "$NOT") $(says three "$WAY") $(says three 'Add vault')"; is "all of it is in one folder" "1 0" "$(aside | wc -w | tr -d ' ') $(files | grep -vc '^./before-')"; is "every byte is what it was" same "$(sums | comm -13 - "$v.sums" | wc -l | grep -qx 0 && echo same)"
c="a slot held instead: "; up three; first; s=$(ls -d "$v"/slots/* | head -1); walk three "sleep\t2\nstate\nhold\t6\n$START" & w=$!; held; free; is "another program has a slot" holds "$(hold "$s"; echo $h > "$t/pid")"; h=$(cat "$t/pid"); wait $w
is "it says that not all could be moved" yes "$(says three "$NOT")"; stays; free; sleep 1; whole; walk open "$OPEN"; is "and once it is free the old vault opens with its picture" yes "$(opens open)"
good=$(grep -c '^ok ' "$t/lines") bad=$(grep -c '^FAIL' "$t/lines"); echo "$good good, $bad bad"; [ "$bad" = 0 ]
