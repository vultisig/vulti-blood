#!/bin/bash
# controls.sh FOLDER     can the looks of rounds.sh fail? One byte of a slot changed: 26.9's own look must be red. Ours with another name for the slots' key (other.apk): it must
# open no vault. Without either, both open. The folder is put back in between.
set -uo pipefail; . "$(dirname "$0")/lib.sh"; ready; B=/data/local/tmp/before; real=0
must_fail() { n=$1; shift; was=$bad; "$@" > "$S/control" 2>&1; if [ "$bad" -gt "$was" ]; then bad=$was; say "seen: $n"; else say "NOT SEEN: $n"; tail -20 "$S/control"; real=$((real + 1)); fi; }
a uninstall $P > /dev/null 2>&1; T=300 a install "$W/maker.apk" | tail -1; maker make 2 made; maker check 2 check-0; local_only
sh_ "am force-stop $P; rm -rf $B; mkdir $B; cp -a $R/. $B/"; back() { sh_ "am force-stop $P; find $R -mindepth 1 -maxdepth 1 -exec rm -rf {} +; cp -a $B/. $R/; restorecon -R $R"; }
say "one byte of each slot of the first vault's folder"; sh_ "cd $R/no_backup/vulti/homes/0/slots; for f in *; do printf x | dd of=\$f bs=1 seek=100 conv=notrunc 2> /dev/null; done; ls | wc -l"; must_fail "a changed slot" maker check 2 control-slot; back
say "26.9 with all of it back"; maker check 2 check-1
put other; must_fail "another name for the slots' key" ours_opens 0 'first test vault'; back
say "ours as it is"; put ours; ours_opens 0 'first test vault'; ours_opens 1 'second test vault'
[ $((bad + real)) = 0 ] && say "controls: as expected" || { say "controls: $bad WRONG, $real not seen"; exit 1; }
