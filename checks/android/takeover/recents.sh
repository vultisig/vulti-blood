#!/bin/bash
# recents.sh FOLDER     one app is left among the recent ones with its vault open, the other is installed over it and then started, once from the recent apps and once by its
# icon; both ways. It has to come up with its own first page: no crash, no black screen.
set -uo pipefail; . "$(dirname "$0")/lib.sh"; ready
a uninstall $P > /dev/null 2>&1; T=300 a install "$W/maker.apk" | tail -1; maker make 2 made; maker check 2 check-0; preferences
tasks() { sh_ 'dumpsys activity recents' | grep -oE 'realActivity=[^ ]*|(A|I)=[0-9]*:?[a-z.]+' | grep -E 'vulti|test' | sort | uniq -c | tr -s ' ' | tr '\n' ';' | sed "s/^/    recent tasks $1: /"; echo; }   # Android's own list: has the card stayed?
comes() { # HOW WHAT: started, is it there?
    a logcat -b crash -c; a logcat -b main -c; n=$(echo "$2-$1" | tr ' ' -)
    tasks "before the start"; if [ "$1" = recents ]; then sh_ 'input keyevent 187; sleep 3'; printf 'shot %s-list\n' "$n" | walk > /dev/null; sh_ 'input tap 360 700'; else sh_ "monkey -p $P -c android.intent.category.LAUNCHER 1" > /dev/null; fi; sleep 10
    f=$(front); printf 'list\nshot %s\n' "$n" | walk 2>&1 | masked > "$S/$n"; a exec-out screencap > "$S/raw"; c=$(python3 -c 'import sys; d = open(sys.argv[1], "rb").read()[16:]; print(len({d[i:i + 4] for i in range(0, len(d), 404)}))' "$S/raw"); rm -f "$S/raw"
    x=$(a logcat -b crash -d | grep -c "FATAL\|Fatal signal"); say "$2, by $1: in front $(echo "$f" | grep -oE "$P[^ }]*"), $c colours, $x crashes, on the screen: $(grep '|' "$S/$n" | cut -d'|' -f2 | head -6 | tr '\n' ';')"
    [[ $f == *$P* ]] && [ "$x" = 0 ] && [ "$c" -ge 8 ] && grep -q 'Unlock' "$S/$n" || { wrong "$2, by $1, did not come up"; a logcat -b crash -d | masked | head -40; }; }
theirs_opens() { # the released app's own screens, to its open vault
 # begun by its icon, as a person does: the task is MainActivity's
    sh_ "am force-stop $P"; open_; sh_ "monkey -p $P -c android.intent.category.LAUNCHER 1" > /dev/null; sleep 6; sh_ "am start -W -n $P/com.vulti.app.Maker --es op scan" > /dev/null; owner_comes
    printf '%s\n' 'see Passphrase 40' 'field Passphrase = test phrase nine lamps' 'field Vault name = first test vault' 'tap Open' 'see site1* 60' "shot theirs-open-$1" | walk 2>&1 | masked > "$S/theirs-$1" || { wrong "26.9 does not open its vault by its own screens"; tail -40 "$S/theirs-$1"; }; owner_goes; sh_ 'input keyevent HOME'; sleep 2; tasks "with 26.9 left"; }
ours_open_left() { # ours with its vault open, left by Home
    keep=1 ours_opens 0 'first test vault'; sh_ 'input keyevent HOME'; sleep 2; }
first=1; for how in recents icon; do
    say "26.9 is left with its vault open"; theirs_opens $how; put ours; [ $first = 0 ] || { local_only; first=0; }; comes $how "ours after 26.9"
    say "ours is left with its vault open"; ours_open_left; put maker -d; comes $how "26.9 after ours"
done
maker check 2 check-1; lines() { grep -E '^(net |home [0-9] (vault|decoy|get|last|code|passkey|getkey|file))' "$S/$1"; }; diff <(lines check-0) <(lines check-1) && say "26.9 finds all as it was" || wrong "26.9 finds something else than before"
[ $bad = 0 ] && say "recents: as expected" || { say "recents: $bad WRONG"; exit 1; }
