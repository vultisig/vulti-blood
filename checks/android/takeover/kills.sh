#!/bin/bash
# kills.sh FOLDER     ours starts for the FIRST time over 26.9 and is killed, sooner and later: before each start the app's folder is put back as 26.9 left it. No file of
# 26.9's may change or go (main.roster is either the old one or the one a whole start makes), no key take another's place. Then ours opens the vaults, and 26.9 after it.
set -uo pipefail; . "$(dirname "$0")/lib.sh"; ready; B=/data/local/tmp/before
a uninstall $P > /dev/null 2>&1; T=300 a install "$W/maker.apk" | tail -1; maker make 2 made; maker check 2 check-0; [ $bad = 0 ] || { say "26.9 itself could not make or open its vaults here: ours was never started, nothing is said of it"; exit 1; }; preferences; put ours; local_only; store files-0; theirs files-0; prefs prefs-0; keys keys-0; open_
sh_ "am force-stop $P; rm -rf $B; mkdir $B; cp -a $R/. $B/; sync"; back() { sh_ "am force-stop $P; find $R -mindepth 1 -maxdepth 1 -exec rm -rf {} +; cp -a $B/. $R/; restorecon -R $R; sync"; }
look() { store files-k; prefs prefs-k; keys keys-k; }; rosters() { grep '/main.roster$' "$S/$1" | cut -c1-12 | tr '\n' ' '; }
back; store files-k; cmp "$S/files-0" "$S/files-k" || { echo "the folder does not come back as it was"; exit 1; }
sh_ "am start -W -n $P/com.vulti.app.MainActivity" | grep -E 'TotalTime|Status'; sleep 12; sh_ "am force-stop $P"; look; cp "$S/files-k" "$S/files-whole"
say "a whole first start: new files $(comm -13 <(cut -c67- "$S/files-0" | sort) <(cut -c67- "$S/files-k" | sort) | tr '\n' ' '); main.roster $(rosters files-0) -> $(rosters files-whole)"
[ -z "$(spoiled files-0 files-k)$(gone keys-0 keys-k)" ] || wrong "$(spoiled files-0 files-k) $(gone keys-0 keys-k)"; [ -z "$(gone prefs-0 prefs-k)" ] || wrong "a preference changed: $(gone prefs-0 prefs-k | cut -c67-)"
early=0 n=0
for d in ${KILLS:-0 0.02 0.04 0.06 0.08 0.1 0.12 0.15 0.18 0.21 0.25 0.3 0.35 0.4 0.5 0.6 0.7 0.85 1.0 1.2 1.5 2.0 2.5 3.0 4.0 6.0} $(python3 -c 'import random; r = random.Random(27); print(*(round(r.uniform(0, 1), 3) for _ in range(12)))'); do
    alive; for _ in 1 2 3 4; do f0=$fell; back; s=$(sh_ "(am start -n $P/com.vulti.app.MainActivity > /dev/null &); i=0; while ! p=\$(pidof $P); do i=\$((i+1)); [ \$i -lt 2000 ] || exit; done; sleep $d; kill -9 \$p && echo killed"); sleep 0.5; sh_ "am force-stop $P"; alive; look; alive; [ $fell != $f0 ] || break; say "the one of $d s is done once more"; done; n=$((n + 1))
    [ "$s" = killed ] || wrong "it was not killed after $d s: $s"; more=$(comm -13 <(cut -c67- "$S/files-0" | sort) <(cut -c67- "$S/files-k" | sort) | wc -l); all=$(comm -13 <(cut -c67- "$S/files-0" | sort) <(cut -c67- "$S/files-whole" | sort) | wc -l)
    say "killed $d s after its process was there: $more of $all new files, main.roster $(rosters files-k), keys gone $(gone keys-0 keys-k | wc -l)"; [ "$more" -ge "$all" ] || early=$((early + 1))
    [ -z "$(spoiled files-0 files-k)$(gone keys-0 keys-k)" ] || wrong "$(spoiled files-0 files-k | tr '\n' ' ') $(gone keys-0 keys-k)"; [ -z "$(gone prefs-0 prefs-k)" ] || wrong "a preference changed: $(gone prefs-0 prefs-k | cut -c67-)"
    x=$(grep "/main.roster\$" "$S/files-k" | grep -vxFf "$S/files-0" | grep -vxFf "$S/files-whole"); [ -z "$x" ] || say "main.roster is neither the old one nor the whole start's: $x"
    case " ${OPENS:-0.06 0.15 0.4 1.5} " in *" $d "*) say "after this kill, a start that is left alone"; ours_opens 0 'first test vault'; ours_opens 1 'second test vault'; look
        [ -z "$(beyond files-0 files-k)$(gone keys-0 keys-k)" ] || wrong "after it: $(beyond files-0 files-k | tr '\n' ' ') $(gone keys-0 keys-k)" ;; esac
done
say "$n kills (the emulator fell $fell times, and those were done again), $early of them before all of its new files were there"; [ $early -ge 5 ] || wrong "too few kills fell into the first start: the times are wrong"
say "after the last of them, a start that is left alone"; ours_opens 0 'first test vault'; ours_opens 1 'second test vault'; sh_ "am force-stop $P"; keys keys-z; [ -z "$(gone keys-0 keys-z)" ] || wrong "keys are gone: $(gone keys-0 keys-z)"
say "26.9 over ours"; put maker -d; maker check 2 check-z; lines() { grep -E '^(net |home [0-9] (vault|decoy|get|last|code|passkey|getkey|file))' "$S/$1"; }
diff <(lines check-0) <(lines check-z) && say "26.9 finds all as it was: logins, decoys, Get, its own address on the net" || wrong "26.9 finds something else than before"
[ $bad = 0 ] && say "kills: as expected" || { say "kills: $bad WRONG"; exit 1; }
