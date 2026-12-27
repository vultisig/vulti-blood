#!/bin/bash
# one.sh OUT CORE : "Make a new code and key" on a vault of one, in each app, then the old picture and the new picture and code on it.
E=SCRATCH/mac3/e76; A=SCRATCH/mac3/a3; K=$E/ek; out=$1; core=$2; l=$out/log
[ ! -e $A/vaults/road57-$(basename $1) ] || { echo "folder is there"; exit 2; }
mkdir -p $l $out/xb $out/xs $out/blood $A/vaults/road57-$(basename $out); cp -R $E/wbase/base/. $out/blood/; cp $E/wbase/base/picture.png $out/xb/; cp -R $A/vaults/v2-base/. $A/vaults/road57-$(basename $out)/; cp $A/xfer/picture.png $out/xs/
export PATH=$E/net1/bin:$PATH
for s in nk nk2; do
 VULTI_XFER=$out/xb VULTI_NAME="Test Mac Blood" timeout 150 $E/vulti-ui walk $out/blood $K/s/$s.blood > $l/$s-blood.log 2>&1
 sed "s|	/x/|	$out/xs/|" $K/s/$s.swift > $l/$s-swift.txt; VULTI_PROBE_TYPE=_vbtesta._tcp VULTI_PROBE_GOON=1 VULTI_PROBE_DIR=$A/vaults/road57-$(basename $out) VULTI_PROBE_NAME="Test Mac Swift" VULTI_PROBE_SCRIPT=$l/$s-swift.txt VULTI_PROBE_LIMIT=150 VULTI_BENCH_LIMIT=155 \
  $A/$core/bin/launch /usr/bin/sandbox-exec -D HOME=$HOME -f DEV/Vulti/vulti-blood/reports/handoff/mac/baseline-time/isolate.sb "$A/$core/bin/B/Vulti Blood.app/Contents/MacOS/Vulti Blood" -ApplePersistenceIgnoreState YES -AppleLanguages '(en)' > $l/$s-swift.log 2>&1
done
for f in $l/*.log; do echo "$(basename $f): $(grep -cE '^ *[0-9]* *ok  ' $f) ok, $(grep -c FAIL $f) fail"; done; grep -H FAIL $l/*.log | sed "s|$l/||" | cut -c1-220
