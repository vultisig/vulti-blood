#!/bin/bash
# anew.sh PROGRAMS      the main vault's file is open in another program that shares it with nobody (hold.exe), as a scanner or a backup has it: what the app says at the
# first start and at the second, and what "Start anew on this device" then does: Windows moves no folder with an open file in it. Nothing of the vault may be lost, it must
# say that not all could be moved, and once the file is free the old vault or a new one must be to be had. In Git Bash; on Linux with WINE=the script that starts Wine.
set -u; here=$(cd "$(dirname "$0")" && pwd) root=$(cd "$(dirname "$0")/../.." && pwd) p=$(cd "$1" && pwd) t=$(mktemp -d)
if [ -n "${WINE:-}" ]; then run() { local x=$1; shift; "$WINE" "$x" "$@"; }; m() { echo "Z:$1"; }; else run() { "$@"; }; m() { cygpath -m "$1"; }; fi
is() { if [ "$3" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1: \"${3:0:400}\", not \"$2\""; fi | tee -a "$t/lines"; }
walk() { printf "$2" > "$t/$1.txt"; local x=("$p/vulti.exe"); [ -z "${WINE:-}" ] || x=("$WINE" "$p/vulti.exe"); timeout 60 "${x[@]}" walk "$(m "$v")" "$(m "$t/$1.txt")" 2>&1 | tr -d '\r' > "$t/$1"; grep -q 'screen ' "$t/$1" || echo "     $1 said nothing of its screen: $(head -c 300 "$t/$1")"; }
says() { grep -qF "$2" "$t/$1" && echo yes || echo no; }
files() { (cd "$v" && find . -type f \( -path '*main/*' -o -path '*slots/*' \) ! -name '*.lock' ! -name unread | sort); }
sums() { (cd "$v" && find . -type f \( -path '*main/*' -o -path '*slots/*' \) ! -name '*.lock' ! -name unread -exec sha256sum {} + 2> /dev/null | cut -c1-64 | sort); }
v=$t/v; mkdir "$v"; run "$p/vulti.exe" walk "$(m "$v")" "$(m "$root/blood/ui_app/scripts/create.txt")" > "$t/make" 2>&1
is "a vault" yes "$([ -s "$v/main/vault.bin" ] && ! grep -q '^FAIL' "$t/make" && echo yes)"; files > "$t/was"; sums > "$t/sums"; echo "     $(wc -l < "$t/was") files: $(paste -sd' ' "$t/was")"
OPEN='wait\tlocked\t8\npress\tUnlock\nwait\tkeyopen\t3\ndrop\tpicture.png\nwait\temergencyopen\t20\ntype\tVault name\tblood test one\npress\tOpen\nwait\tunlocked\t10\nstate\nend\n'
o=$v; v=$t/copy; cp -r "$o" "$v"; walk zero "$OPEN"; is "a copy of it opens with its picture" yes "$(grep -q '^ok   wait unlocked' "$t/zero" && echo yes || grep -a -m2 '^FAIL' "$t/zero" | head -c 300)"
rm -rf "$t/copy2"; cp -r "$o" "$t/copy2"; mkdir "$t/copy2/before"; mv "$t/copy2/slots" "$t/copy2/before/"; v=$t/copy2; walk half "$OPEN"; is "and one whose slots lie aside does not (so the check below can fail)" no "$(grep -q '^ok   wait unlocked' "$t/half" && echo yes || echo no)"; echo "     it says: $(grep -a -m1 'screen ' "$t/half" | cut -c1-260)"; v=$o
run "$p/hold.exe" "$(m "$v/main/vault.bin")" > "$t/hold" 2>&1 & h=$!; for _ in $(seq 50); do grep -q . "$t/hold" && break; sleep 0.2; done; is "another program has it" holds "$(tr -d '\r' < "$t/hold")"
W="This vault's file on this device can't be read"
walk one 'sleep\t2\nstate\ntree\nend\n'; is "the first start says that it cannot be read, and offers nothing else" "yes no" "$(says one "$W") $(says one 'Start anew on this device')"
# The page wants a second start two minutes after the first that failed: the first is made older.
[ -e "$v/main/unread" ] && touch -d '5 minutes ago' "$v/main/unread"; echo "     the note of the first: $(ls "$v/main/unread" 2>&1 | head -1)"
walk two 'sleep\t2\nstate\ntree\nend\n'; is "the second has the page with the way out" "yes yes" "$(says two "$W") $(says two 'Start anew on this device')"
walk three 'sleep\t2\npress\tStart anew on this device\nsleep\t0.5\ntype\tType START\tSTART\npress\tStart anew\nsleep\t3\nstate\ntree\nend\n'
is "Start anew with the file still held: it says that not all could be moved" yes "$(says three 'The old files could not all be moved out of the way')"
echo "     then: $(files | paste -sd' ')"; is "and every file is still somewhere" "$(wc -l < "$t/was")" "$(files | wc -l)"
walk four 'sleep\t2\nstate\ntree\nend\n'; echo "     a new start with it still held: $(grep -a -m1 'screen ' "$t/four"); page $(says four 'Start anew on this device')"; is "a new start with it still held offers no new vault" no "$(says four 'Add vault')"
kill $h 2> /dev/null; [ -z "${WINE:-}" ] && taskkill //F //IM hold.exe > /dev/null 2>&1; [ -n "${WINE:-}" ] && pkill -f "$p/hold.exe" ; wait $h 2> /dev/null; sleep 1
is "once it is free every byte is what it was" same "$(sums | cmp -s - "$t/sums" && echo same || echo "$(sums | comm -3 - "$t/sums" | wc -l) differ")"
walk five 'sleep\t2\nstate\ntree\nend\n'; echo "     a start with it free: $(grep -a -m1 'screen ' "$t/five"); page $(says five 'Start anew on this device'), Unlock $(says five Unlock), Add vault $(says five 'Add vault')"
left=$(cd "$v" && find main slots -type f ! -name '*.lock' ! -name unread 2> /dev/null | wc -l)
if [ "$(says five 'Start anew on this device')" = no ] && [ "$(says five 'Add vault')" = no ]; then walk seven "$OPEN"; is "the old vault opens with its picture" yes "$(grep -q '^ok   wait unlocked' "$t/seven" && echo yes || grep -a -m2 '^FAIL\|error [^-]' "$t/seven" | head -c 300)"
else is "it is no dead end: the page, or all is aside and a new one is offered" yes "$([ "$(says five 'Start anew on this device')" = yes ] && echo yes || { [ "$left" = 0 ] && echo yes; } || echo "$left files of the old vault lie where a new one goes")"; fi
if [ "$(says five 'Start anew on this device')" = yes ]; then walk six 'sleep\t2\npress\tStart anew on this device\nsleep\t0.5\ntype\tType START\tSTART\npress\tStart anew\nsleep\t3\nstate\ntree\nend\n'; is "Start anew then ends in a device with no vault" yes "$(says six 'Add vault')"; echo "     then: $(files | paste -sd' ')"; fi
[ -z "${KEEP:-}" ] || cp -r "$t" "$KEEP"
good=$(grep -c '^ok ' "$t/lines") bad=$(grep -c '^FAIL' "$t/lines"); echo "$good good, $bad bad"; [ "$bad" = 0 ]
