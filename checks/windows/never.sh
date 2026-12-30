#!/bin/bash
# never.sh PROGRAMS      in Git Bash on a real Windows: blood/ui_app/never.py there. A login is changed and saved, and Windows does not come back from replacing one of the
# save's files (hang.c). Lock is pressed over it: the vault must be gone from memory some ten seconds later with that call still out, the program must end when it is told
# to, the next start must say once that the vault was not saved, and the half-made file must be gone.
set -u; here=$(cd "$(dirname "$0")" && pwd) root=$(cd "$(dirname "$0")/../.." && pwd) p=$(cd "$1" && pwd) t=$(mktemp -d); W="Test-1!amber lamp"
is() { if [ "$3" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1: \"${3:0:300}\", not \"$2\""; fi | tee -a "$t/lines"; }
mkdir "$t/made"; m=$(cygpath -m "$t/made"); cd "$t/made"; "$p/vulti.exe" plain "$m/42-totp.png"; for s in "$root/reports/handoff/mac/first-build-probe-3/scripts/create.txt" "$here/fill-login.txt"; do "$p/vulti.exe" walk "$m" "$(cygpath -m "$s")"; done > "$t/make" 2>&1
is "a vault with one login" "0 yes" "$(grep -c '^FAIL' "$t/make") $(grep -q 'waitentries 1  1 entries' "$t/make" && echo yes)"
sed -n '1,/^wait	unlocked/p' "$here/fill-login.txt" > "$t/open.txt"
half() { find "$1" -name '*.blood-tmp-*' | wc -l | tr -d ' '; }
held() { for _ in $(seq 900); do [ -e "$1/held" ] && { sleep 0.4; return 0; }; kill -0 $app 2> /dev/null || return 1; sleep 0.1; done; return 1; }
# The log is held where it is replaced: its half-made file lies there, and the next start finds it and says so. The roster and the slots are held where they are opened,
# before anything is written: nothing is left for the next start to find, and the locked home alone says it.
for where in main/roster.json main/main.log 'slots/*'; do
    case $where in main/main.log) made=1;; *) made=0;; esac
    v="$t/v${where//[^a-z]/}"; cp -r "$t/made" "$v"; w=$(cygpath -m "$v"); { cat "$t/open.txt"; printf 'openentry\tlocalhost\npress\tEdit\ntype\t#1\tbob\nhold\t5\nlockover\tSave\nstate\nhold\t8\nend\n'; } > "$v/s.txt"
    VULTI_THREADS=1 "$p/vulti.exe" walk "$w" "$w/s.txt" > "$v/said" 2>&1 & app=$!; held "$v"; pid=$(cat /proc/$app/winpid); open=$("$p/hang.exe" look $pid "$W" | tr -d '\r')
    files=(); for f in "$v"/$where; do [ -f "$f" ] && files+=("$(cygpath -w "$f")"); done; "$p/hang.exe" "${files[@]}" > "$v/hang" 2>&1 & h=$!; sleep 0.5; rm -f "$v/held"; s=$SECONDS; held "$v"; took=$((SECONDS - s)); shut=$("$p/hang.exe" look $pid "$W" | tr -d '\r'); echo "  $where: password $open while open, $shut locked, after $took s; $(tr -d '\r' < "$v/hang" | paste -sd' ')"
    is "$where: the save came to it and waits in Windows" "1 $made" "$(grep -c '^asked' "$v/hang") $(half "$v")"
    is "$where: the password was there, and is gone while the call is out" "yes 0" "$([ "${open%% *}" -gt 0 ] && echo yes) ${shut%% *}"
    for _ in $(seq 300); do kill -0 $app 2> /dev/null || break; sleep 0.1; done; is "$where: the program ends" yes "$(kill -0 $app 2> /dev/null || echo yes)"; kill $app 2> /dev/null
    is "$where: the locked home says it" yes "$(grep -q 'Could not save the vault' "$v/said" && echo yes)"; kill $h; wait $h 2> /dev/null; sleep 6
    for i in 1 2; do printf 'sleep\t1\nstate\nend\n' > "$v/n.txt"; "$p/vulti.exe" walk "$w" "$w/n.txt" > "$v/n$i" 2>&1; done
    is "$where: the next start says it, the one after does not, and nothing is half made" "$made 0 0" "$(grep -c 'Could not save the vault' "$v/n1") $(grep -c 'Could not save the vault' "$v/n2") $(half "$v")"
    { cat "$t/open.txt"; echo end; } > "$v/o.txt"; "$p/vulti.exe" walk "$w" "$w/o.txt" > "$v/o" 2>&1; is "$where: and the vault opens" "0 yes" "$(grep -c '^FAIL' "$v/o") $(grep -q '^ok   wait unlocked' "$v/o" && echo yes)"
done
good=$(grep -c '^ok ' "$t/lines") bad=$(grep -c '^FAIL' "$t/lines"); echo "$good good, $bad bad"; [ "$bad" = 0 ] && [ "$good" = 19 ]
