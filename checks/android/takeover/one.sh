#!/bin/bash
# one.sh FOLDER     the least that has to be seen on a version of Android: 26.9 makes ONE vault, ours starts over it and opens it, 26.9 opens it again after ours.
set -uo pipefail; . "$(dirname "$0")/lib.sh"; ready
say "26.9: one vault"; a uninstall $P > /dev/null 2>&1; T=300 a install "$W/maker.apk" | tail -1; maker make 1 made; maker check 1 check-0
[ $bad = 0 ] || { say "26.9 itself could not make or open its vault here: ours was never started, nothing is said of it"; exit 1; }
preferences; store files-0; theirs files-0; prefs prefs-0; keys keys-0; say "ours over 26.9"; put ours; local_only
ours_starts; store files-k; prefs prefs-k; keys keys-k; [ -z "$(spoiled files-0 files-k)$(gone keys-0 keys-k)" ] || wrong "by a start alone: $(spoiled files-0 files-k | tr '\n' ' ') $(gone keys-0 keys-k)"
x=$(gone prefs-0 prefs-k | cut -c67- | tr '\n' ' '); say "after a start: $(wc -l < "$S/files-0") files of 26.9's looked at, $(wc -l < "$S/keys-0") keys, preferences that differ: ${x:-none}"; [ -z "${x//watch-link.xml /}" ] || wrong "a preference changed: $x"
ours_opens 0 'first test vault' login; store files-k; keys keys-k; x="$(beyond files-0 files-k)$(gone keys-0 keys-k)"; say "opening wrote: $(spoiled files-0 files-k | cut -c1-40 | tr '\n' ' ')"; [ -z "$x" ] || wrong "changed or gone beyond what an opening writes: $(echo $x)"
ours_opens 0 'first test vault'; grep -q after.update.example "$S/open-0" && say "the login that ours added is there after a new start" || wrong "the login that ours added is not there"
say "26.9 over ours"; put maker -d; maker check 1 check-1; n=$(grep '^home 0 vault' "$S/check-1" | grep -oE 'logins [0-9]+'); [ "$n" = "logins 13" ] && say "26.9 counts 13 logins: its 12 and the one of ours" || wrong "26.9 counts ${n:-nothing}"
[ $bad = 0 ] && say "one: as expected" || { say "one: $bad WRONG"; exit 1; }
