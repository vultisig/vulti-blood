#!/bin/bash
# folders.sh: what needs a person, by the test build of the same source, without the crash text: its keys lie in a test folder, and it asks nobody.
set -u
here=$PWD/mine/checks/mac/start prog=$PWD/prog S=$HOME/seen; mkdir -p "$HOME/f" "$S"; cd "$HOME/f"; bad=0
yes() { if eval "$2"; then echo "ok    $1"; else echo "WRONG $1"; bad=1; fi; }
for n in now was276 was279; do mkdir -p $n; tar xf "$HOME/$n.tar" -C $n; echo "$n: $(shasum -a 256 < $n/vulti-ui-driver | cut -c1-16), crash text in $(grep -aoE '[a-z0-9_]\.blood:[0-9]' $n/vulti-ui-driver | wc -l | tr -d ' ') places"; done
A=$PWD/now/vulti-ui-driver
echo "== the project's walks"; s=$(date +%s); sh "$prog/blood/ui_app/walk.sh" "$A" "$PWD/walks" > walks.txt 2>&1; echo "walk.sh ended with $? after $(($(date +%s) - s)) s"; tail -25 walks.txt
yes "the walks made a vault" '[ -s walks/base/main/vault.bin ]'; [ -s walks/base/main/vault.bin ] || { tail -30 walks/log/create.txt; exit 1; }
OPEN='wait\tlocked\t8\npress\tUnlock\nwait\tkeyopen\t5\ndrop\tpicture.png\nwait\temergencyopen\t20\ntype\tVault name\tblood test one\npress\tOpen\nwait\tunlocked\t15\nsleep\t0.5\n'
add() { printf 'nav\tadd\nsleep\t0.5\ntype\t#0\twww.%s.example\ntype\t#1\tada\ntype\t#2\tTest-1!%s\n' "$1" "$1"; }
walk() { "$1" walk "$2" "$3" > "$3.log" 2>&1; }
echo "== killed while it is open, before, in and after a save"; v=$PWD/kill; cp -R walks/base "$v"; opened=0 kept=0 after=0 n=30
for i in $(seq $n); do
    rm -f "$v/held"
    # The save comes one second after `held`; the kill 900 to 1400 ms after it. Every third time long after the save, and then the login has to be there.
    { printf "$OPEN"; add "k$i"; printf 'hold\t1\npress\tSave\nsleep\t20\nend\n'; } > k.txt
    "$A" walk "$v" k.txt > k.log 2>&1 & p=$!
    for _ in $(seq 400); do [ -e "$v/held" ] && break; sleep 0.05; done; [ -e "$v/held" ] && opened=$((opened+1)) || { echo "round $i did not open"; grep -a '^FAIL' k.log | head -3; }
    if [ $((i % 3)) = 0 ]; then sleep 4; else perl -e "select undef, undef, undef, 0.9 + rand(0.5)"; fi
    kill -9 $p; wait $p 2> /dev/null
    if [ $((i % 3)) = 0 ]; then after=$((after+1)); { printf "$OPEN"; printf 'rows\nend\n'; } > r.txt; walk "$A" "$v" r.txt; grep -qa "k$i.example" r.txt.log && kept=$((kept+1)) || echo "round $i: its login is not there"; fi
done
{ printf "$OPEN"; printf 'rows\nstate\npress\tLock\nwait\tlocked\t5\nend\n'; } > r.txt; walk "$A" "$v" r.txt; echo "opened after each kill: $opened of $n; saved long before the kill and there: $kept of $after; logins at the end: $(grep -aoE 'k[0-9]+\.example' r.txt.log | sort -u | wc -l | tr -d ' ')"; grep -a '^FAIL\|trap' r.txt.log
yes "it opened each time and lost no saved login" '[ $opened = $n ] && [ $kept = $after ]'
for o in was276 was279; do
    echo "== a folder made by $o"; v=$PWD/old-$o; mkdir "$v"; B=$PWD/$o/vulti-ui-driver; cp "$prog/blood/ui_app/scripts/create.txt" $o-c.txt; walk "$B" "$v" $o-c.txt
    { printf "$OPEN"; add old1; printf 'press\tSave\nwaitentries\t1\t10\nsleep\t1\nrows\npress\tLock\nwait\tlocked\t5\nend\n'; } > $o-1.txt; walk "$B" "$v" $o-1.txt
    yes "$o makes it, with a login" '[ -s "$v/main/vault.bin" ] && grep -qa old1.example $o-1.txt.log && ! grep -qa "^FAIL" $o-c.txt.log $o-1.txt.log'; grep -a '^FAIL' $o-c.txt.log $o-1.txt.log | head -5
    { printf "$OPEN"; printf 'rows\n'; add new1; printf 'press\tSave\nwaitentries\t2\t10\nsleep\t1\nrows\npress\tLock\nwait\tlocked\t5\nend\n'; } > $o-2.txt; walk "$A" "$v" $o-2.txt; grep -a '^FAIL' $o-2.txt.log | head
    yes "the new one opens it, has its login, and adds one" 'grep -qa old1.example $o-2.txt.log && grep -qa new1.example $o-2.txt.log && ! grep -qa "^FAIL" $o-2.txt.log'
    { printf "$OPEN"; printf 'rows\nend\n'; } > $o-3.txt; walk "$A" "$v" $o-3.txt; yes "both are there at the next start" 'grep -qa old1.example $o-3.txt.log && grep -qa new1.example $o-3.txt.log'
done
yes "no trap in any log" '! grep -la "blood trap" *.log walks/log/*.txt'
yes "no crash report" '! ls "$HOME"/Library/Logs/DiagnosticReports/vulti* > /dev/null 2>&1'; exit $bad
