#!/bin/bash
# rounds.sh FOLDER     26.9 makes two vaults, ours opens both over it and adds a login, 26.9 opens both again, ours once more. 26.9's preferences stay byte for byte.
set -uo pipefail; . "$(dirname "$0")/lib.sh"; ready
say "26.9: two vaults"; a uninstall $P > /dev/null 2>&1; T=300 a install "$W/maker.apk" | tail -1; maker make 2 made; maker check 2 check-0; [ $bad = 0 ] || { say "26.9 itself could not make or open its vaults here: ours was never started, nothing is said of it"; exit 1; }; preferences
sh_ "settings put secure autofill_service $P/com.vulti.app.VultiAutofillService; settings put secure credential_service $P/com.vulti.app.VultiCredentialService"
same() { # what has to be as it was before ours came, $1: after what
    cmp -s "$S/chosen-a" "$S/chosen-b" || wrong "$1: Android's choice of who fills changed: $(gone chosen-b chosen-a)"
    [ "$(grep tailcat "$S/net-a")" = "$(grep tailcat "$S/net-b")" ] || wrong "$1: tailcat.json: $(grep tailcat "$S/net-a"), now $(grep tailcat "$S/net-b")"
    x=$(gone prefs-a prefs-b | cut -c67- | grep -vxF reminder.xml); if [ "$x" = watch-link.xml ]; then w=$(sh_ "cat $R/shared_prefs/$x"); [[ $w == *02:00:00:00:00:01* && $w == *asked* ]] && { x=; say "$1: watch-link.xml has its address and the key asked"; }; fi; [ -z "$x" ] || wrong "$1: preferences changed: $(echo $x)"; [ -z "$(gone keys-a keys-b)" ] || wrong "$1: keys are gone: $(gone keys-a keys-b)"
    say "$1: looked at $(wc -l < "$S/files-a") files, $(wc -l < "$S/prefs-a") preferences, $(wc -l < "$S/keys-a") keys, the address on the net, who fills"; }
look() { store "files-$1"; prefs "prefs-$1"; keys "keys-$1"; chosen "chosen-$1"; net "net-$1"; }
lines() { grep -E '^(net |home [0-9] (vault|decoy|get|last|code|passkey|getkey|file))' "$S/$1"; }
for round in 1 2; do
    say "ROUND $round: ours over 26.9"; look a; [ $round = 2 ] || theirs files-a; put ours; [ $round = 2 ] || local_only; sh_ "ls $R/no_backup/vulti/local-only" | grep -q '^/' || { echo "local-only is gone"; exit 1; }
    services=$(sh_ "dumpsys package $P"); for c in VultiAutofillService VultiCredentialService; do [[ $services == *com.vulti.app.$c* ]] || wrong "no $c in ours"; done
    ours_starts; look b; same "a start of ours"; x=$(spoiled files-a files-b); [ -z "$x" ] || wrong "files of 26.9's changed or gone by a start alone: $(echo $x)"
    say "new preferences: $(comm -13 <(cut -c67- "$S/prefs-a") <(cut -c67- "$S/prefs-b") | tr '\n' ' '); ours own address: $(grep -v tailcat "$S/net-b" | cut -c1-12,65- | tr '\n' ';')"
    cp "$S/net-b" "$S/net-first"; ours_starts; net net-b; cmp -s "$S/net-first" "$S/net-b" || wrong "a second start changed the address: $(gone net-b net-first)"
    alive; [ $round = 1 ] && add=login || add=; ours_opens 0 'first test vault' $add; ours_opens 1 'second test vault'; look b; same "both vaults opened in ours"
    say "opening wrote: $(spoiled files-a files-b | sed 's#slots/\(......\)[0-9a-f]*#slots/\1#' | tr '\n' ' ')"; x=$(beyond files-a files-b); [ -z "$x" ] || wrong "changed or gone beyond that: $(echo $x)"
    [ $round = 1 ] || break
    say "26.9 over ours"; put maker -d; alive; maker check 2 check-1
    diff <(lines check-0 | grep -vE '^home 0 (vault|last)') <(lines check-1 | grep -vE '^home 0 (vault|last)') && say "26.9 finds the second vault, both decoys, Get, the 2FA code, the passkey and its count, the file and its address on the net as they were" || wrong "26.9 finds something else than before"
    v=$(sed -n 's/^home 0 vault \([0-9a-f]*\) .*/\1/p' "$S/check-0"); grep -q "^home 0 vault $v logins $((1 + $(sed -n "s/^home 0 vault .* logins \([0-9]*\) .*/\1/p" "$S/check-0"))) " "$S/check-1" && grep '^home 0 last' "$S/check-1" | grep -q 'after.update.example|zoe|' && say "and in the first vault its logins and the one of ours" || wrong "the first vault: $(grep -E '^home 0 (vault|last)' "$S/check-1")"
done
say "26.9 once more, under the number of ours, as an ordinary update"; put high; maker check 2 check-2; diff <(lines check-1) <(lines check-2) && say "as after the first round" || wrong "26.9 finds something else than after the first round"
[ $bad = 0 ] && say "rounds: as expected" || { say "rounds: $bad WRONG"; exit 1; }
