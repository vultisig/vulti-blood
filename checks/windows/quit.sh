#!/bin/bash
# quit.sh PROGRAMS      in Git Bash on a real Windows: a session that ends in the breath after Save was pressed (quit.ps1). With 1, 1,000 and 10,000 logins: the login typed last is there at the
# next start. With nothing to save: how long Windows waits. With a disk that does not answer (hang.exe): that the wait ends, and the vault opens afterwards, with the login or without it.
set -u; here=$(cd "$(dirname "$0")" && pwd) root=$(cd "$(dirname "$0")/../.." && pwd) p=$(cd "$1" && pwd) t=$(mktemp -d); export VULTI_TEST_KEYS=1
is() { if [ "$2" = yes ]; then echo "ok   $1"; else echo "FAIL $1"; fi | tee -a "$t/lines"; }
walk() { "$p/vulti.exe" walk "$(cygpath -m "$1")" "$(cygpath -m "$2")" 2>&1 | tr -d '\r'; }
ps() { timeout 400 powershell -NoProfile -STA -ExecutionPolicy Bypass -File "$(cygpath -w "$here/quit.ps1")" "$(cygpath -w "$p/vulti.exe")" "$(cygpath -w "$1")" "${@:2}" | tr -d '\r'; }
open=$(sed -n '1,/^wait	unlocked/p' "$here/fill-login.txt"); mkdir "$t/one"; "$p/vulti.exe" plain "$(cygpath -m "$t/one/42-totp.png")"
{ walk "$t/one" "$root/blood/ui_app/scripts/create.txt"; walk "$t/one" "$here/fill-login.txt"; } > "$t/made"; is "a vault with one login" "$(grep -q '^FAIL' "$t/made" || grep -q '^ok   waitentries 1' "$t/made" && echo yes)"
for n in 1 1000 10000; do
    v=$t/v$n; cp -r "$t/one" "$v"; if [ $n -gt 1 ]; then printf '%s\nbenchlogins\t%s\nwaitquick\t10\nlock\nwait\tlocked\t20\nend\n' "$open" $((n - 1)) > "$t/m.txt"; walk "$v" "$t/m.txt" > "$t/made"; is "$n logins" "$(grep -q '^FAIL' "$t/made" || echo yes)"; fi
    ps "$v" rest > "$t/said"; is "$n logins, nothing to save: $(grep -E '^(kept|the program)' "$t/said" | paste -sd,)" "$(grep -q '^FAIL' "$t/said" || grep -q '^kept' "$t/said" && echo yes)"; grep -A30 '^FAIL' "$t/said"
    ps "$v" save quit.example "Quit-$n!word" > "$t/said"; w=$(grep -oE '^kept Windows waiting [0-9]+' "$t/said" | grep -oE '[0-9]+$'); grep -A30 '^FAIL' "$t/said"
    sleep 6; printf 'sleep\t1\nstate\nend\n' > "$t/s.txt"; walk "$v" "$t/s.txt" > "$t/first"; printf '%s\nwaitentries\t%s\t20\ncompare\tquit.example\tada\tQuit-%s!word\t\nend\n' "$open" $((n + 1)) $n > "$t/s.txt"; walk "$v" "$t/s.txt" > "$t/after"
    is "$n logins, Save and the end of the session: Windows waited ${w:-?} ms; the login is $(grep -q '^ok   compare' "$t/after" && echo there || echo "gone: $(grep -m2 '^FAIL' "$t/after" | paste -sd' ')")$(grep -q 'Could not save\|may not be saved' "$t/first" && echo ', and the next start says that a save was cut off')" "$(! grep -q '^FAIL' "$t/after" && [ "${w:-9999}" -lt 5000 ] && echo yes)"
    c=$t/c$n; if [ $n = 1 ]; then cp -r "$t/one" "$c"; else cp -r "$v" "$c"; fi; m=$([ $n = 1 ] && echo 2 || echo $((n + 2))); ps "$c" close closed.example "Close-$n!word" > "$t/said"; grep -A30 '^FAIL' "$t/said"; sleep 6
    printf '%s\nwaitentries\t%s\t20\ncompare\tclosed.example\tada\tClose-%s!word\t\nend\n' "$open" $m $n > "$t/s.txt"; walk "$c" "$t/s.txt" > "$t/after"
    is "$n logins, Save and the window closed at once: $(grep '^closed' "$t/said"); the login is $(grep -q '^ok   compare' "$t/after" && echo there || echo "gone: $(grep -m2 '^FAIL' "$t/after" | paste -sd' ')")" "$(! grep -q '^FAIL' "$t/after" && grep -q '^closed: the program was gone' "$t/said" && echo yes)"
done
v=$t/held; cp -r "$t/one" "$v"; ps "$v" save quit.example 'Quit-held!word' "$(cygpath -w "$p/hang.exe")" > "$t/said"; w=$(grep -oE '^kept Windows waiting [0-9]+' "$t/said" | grep -oE '[0-9]+$'); grep -A30 '^FAIL' "$t/said"
sleep 6; printf 'sleep\t1\nstate\nend\n' > "$t/s.txt"; walk "$v" "$t/s.txt" > "$t/first"; printf '%s\nrows\nend\n' "$open" > "$t/s.txt"; walk "$v" "$t/s.txt" > "$t/after"
is "a disk that does not answer: Windows waited ${w:-?} ms; the vault opens, the login is $(grep -q 'quit.example' "$t/after" && echo there || echo not there)$(grep -q 'Could not save\|may not be saved' "$t/first" && echo ', and the next start says it')" "$(grep -q '^ok   wait unlocked' "$t/after" && grep -q 'localhost' "$t/after" && [ "${w:-9999}" -lt 5000 ] && echo yes)"
good=$(grep -c '^ok ' "$t/lines") bad=$(grep -c '^FAIL' "$t/lines"); rm -rf "$t"; echo "$good good, $bad bad"; [ "$bad" = 0 ]
