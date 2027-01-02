#!/bin/bash
# kills.sh FOLDER     ours starts for the first time over 26.9 and is killed, sooner and later. No file of 26.9's may change or go and no key take another's place;
# then a start that is left alone opens both vaults, and 26.9 opens them after it.
set -uo pipefail; . "$(dirname "$0")/lib.sh"; ready
a uninstall $P > /dev/null 2>&1; T=300 a install "$W/maker.apk" | tail -1; maker make 2 4 made; maker check 2 6 check-0; preferences; put ours; local_only; store files-0; prefs prefs-0; keys keys-0; open_
for d in ${KILLS:-0.05 0.1 0.15 0.2 0.3 0.4 0.5 0.6 0.8 1.0 1.3 1.6 2.0 2.5 3.0 4.0 6.0}; do
    s=$(sh_ "am start -n $P/com.vulti.app.MainActivity > /dev/null; sleep $d; p=\$(pidof $P); kill -9 \$p && echo killed \$p; sleep 1"); store files-k; prefs prefs-k; keys keys-k
    g=$(spoiled files-0 files-k); k=$(gone keys-0 keys-k); n=$(gone files-k files-0 | cut -c67- | tr '\n' ' ')
    say "after $d s: ${s:-nothing ran yet}; changed or gone: $(printf %s "$g" | grep -c .), keys gone: $(printf %s "$k" | grep -c .), new keys: $(gone keys-k keys-0 | wc -l), new files: $n"
    [ -z "$g$k" ] || wrong "$g $k"; cmp -s "$S/prefs-0" "$S/prefs-k" || wrong "a preference changed"
done
say "a start that is left alone"; ours_opens 0 'first test vault'; ours_opens 1 'second test vault'; sh_ "am force-stop $P"; prefs prefs-z; cmp -s "$S/prefs-0" "$S/prefs-z" || wrong "a preference changed"
keys keys-z; [ -z "$(gone keys-0 keys-z)" ] || wrong "keys are gone: $(gone keys-0 keys-z)"
say "26.9 over ours"; put maker -d; maker check 2 6 check-z; lines() { grep -E '^home [0-9] (vault|decoy|get|last)' "$S/$1"; }
diff <(lines check-0) <(lines check-z) && say "26.9 finds both vaults as they were: logins, decoys, Get" || wrong "26.9 finds something else than before"
[ $bad = 0 ] && say "kills: as expected" || { say "kills: $bad WRONG"; exit 1; }
