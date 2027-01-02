# Sourced by resets.sh (count): after resets the logins are counted from the vaults by 26.9's own code, not read from a screen; and the names of the files that are empty,
# on a phone that was never reset, in the middle of a first start, after resets, and at the end.
empty() { store files-e; say "$1: $(wc -l < "$S/files-e") files, empty: $(grep e3b0c44298fc "$S/files-e" | cut -c67- | tr '\n' ' ')"; }
counted() { # NAME WANT0 WANT1: what 26.9 finds in each vault
    for h in 0 1; do w=$2; [ $h = 0 ] || w=$3; n=$(grep "^home $h vault" "$S/$1" | grep -oE 'logins [0-9]+' | cut -d' ' -f2); say "vault $h: ${n:-nothing} logins counted from the vault, $w wanted"; [ "$n" = "$w" ] || { red=$((red + 1)); say "  NOT AS MANY"; }; done; }
empty "26.9's own, never reset"; put ours; local_only; sh_ "am force-stop $P; rm -rf $B; mkdir $B; cp -a $R/. $B/; sync"; store files-0; theirs files-0; prefs prefs-0; keyrows keys-0
ours_starts; empty "ours after one whole first start, never reset"; cp "$S/files-e" "$S/files-whole"
ours_opens 0 'first test vault'; ours_opens 1 'second test vault' login; empty "ours has settled, never reset"; sh_ "sync"; sleep 2
for d in 0 0.3 1.2; do say "a reset $d s into an ordinary start"; under $d; empty "after it"; done
ours_opens 0 'first test vault'; ours_opens 1 'second test vault'
say "26.9 over ours, which counts"; put maker -d; maker check 2 check-1; counted check-1 12 13
for h in 0 1; do diff <(grep "^home $h vault" "$S/check-0") <(grep "^home $h vault" "$S/check-1") > /dev/null && say "vault $h is the same to 26.9 as before" || say "vault $h is another to 26.9 than before (vault 1 has the login that ours added)"; done
put ours; local_only
for d in 0.2 0.25 0.3 0.35 0.45; do say "a reset $d s into the first start"; sh_ "am force-stop $P; find $R -mindepth 1 -maxdepth 1 -exec rm -rf {} +; cp -a $B/. $R/; restorecon -R $R; sync"; sleep 4; store files-k; cmp -s "$S/files-0" "$S/files-k" || { echo "the copy is not whole"; exit 1; }
    under $d; compare "first start" spoiled; empty "after it"; say "  empty here and not so after a whole first start: $(grep -xFf <(cut -c67- "$S/files-whole") <(grep e3b0c44298fc "$S/files-e" | cut -c67-) | while read -r f; do grep -F "e3b0c44298fc" "$S/files-whole" | cut -c67- | grep -qxF "$f" || printf '%s ' "$f"; done)"; done
ours_opens 0 'first test vault'; ours_opens 1 'second test vault'; say "26.9 over ours, which counts once more"; put maker -d; maker check 2 check-2; counted check-2 12 12
