#!/bin/bash
# rounds.sh FOLDER     26.9 makes two vaults, ours opens both over it, 26.9 opens both again, ours once more. The preferences of 26.9 stay byte for byte.
set -uo pipefail; . "$(dirname "$0")/lib.sh"; ready
say "26.9: two vaults"; a uninstall $P > /dev/null 2>&1; T=300 a install "$W/maker.apk" | tail -1; maker make 2 made; maker check 2 check-0; preferences; sh_ "settings put secure autofill_service $P/com.vulti.app.VultiAutofillService; settings put secure credential_service $P/com.vulti.app.VultiCredentialService"; store files-0; prefs prefs-0; keys keys-0
say "$(wc -l < "$S/files-0") files, $(wc -l < "$S/prefs-0") preferences, $(wc -l < "$S/keys-0") keys"; lines() { grep -E '^(net |home [0-9] (vault|decoy|get|last))' "$S/$1"; }
for round in 1 2; do
    say "ROUND $round: ours over 26.9"; store files-a; prefs prefs-a; keys keys-a; chosen chosen-a; net net-a; put ours; [ $round = 2 ] || local_only
    sh_ "ls $R/no_backup/vulti/local-only" | grep -q '^/' || { echo "local-only is gone"; exit 1; }
    ours_opens 0 'first test vault'; ours_opens 1 'second test vault'; sh_ "am force-stop $P"; store files-b; prefs prefs-b; keys keys-b; chosen chosen-b
    cmp -s "$S/chosen-a" "$S/chosen-b" && say "AutoFill and passkeys: still $(cut -d' ' -f2 "$S/chosen-b" | head -2 | tr '\n' ' ')" || wrong "Android's choice changed: $(gone chosen-b chosen-a)"
    net net-b; [ "$(grep tailcat "$S/net-a")" = "$(grep tailcat "$S/net-b")" ] && say "the address on the net lies there with its size and time of before" || wrong "tailcat.json: $(grep tailcat "$S/net-a"), now $(grep tailcat "$S/net-b")"
    say "ours own address: $(grep -v tailcat "$S/net-b" | cut -c1-12,65- | tr '\n' ';')"; [ $round = 1 ] || [ -z "$(grep -v tailcat "$S/net-a")" ] || [ -z "$(gone net-a net-b)" ] || wrong "ours own address changed"
    services=$(sh_ "dumpsys package $P"); for c in VultiAutofillService VultiCredentialService; do [[ $services == *com.vulti.app.$c* ]] || wrong "no $c in ours"; done
    cmp -s "$S/prefs-a" "$S/prefs-b" && say "26.9's preferences: byte for byte as they were" || wrong "the preferences changed: $(gone prefs-a prefs-b)"
    [ -z "$(spoiled files-a files-b)" ] && say "every file of 26.9's as it was$(gone files-a files-b | grep -q main.roster && echo ', but main.roster')" || wrong "files of 26.9's changed or gone: $(spoiled files-a files-b | tr '\n' ' ')"
    say "new files: $(comm -13 <(cut -c67- "$S/files-a" | sort) <(cut -c67- "$S/files-b" | sort) | tr '\n' ' ')"
    [ -z "$(gone keys-a keys-b)" ] && say "every key of before is there" || wrong "keys are gone: $(gone keys-a keys-b)"; say "new keys: $(gone keys-b keys-a | tr '\n' ';')"
    [ $round = 1 ] || break
    say "26.9 over ours"; put maker -d; maker check 2 check-$round; diff <(lines check-0) <(lines check-$round) && say "26.9 finds both vaults as they were: logins, decoys, Get" || wrong "26.9 finds something else than before"
done
[ $bad = 0 ] && say "rounds: as expected" || { say "rounds: $bad WRONG"; exit 1; }
