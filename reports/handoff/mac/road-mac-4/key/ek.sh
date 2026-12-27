#!/bin/bash
# ek.sh OUT blood-host|swift-host CORE [PORT] : the device $2 names has the vault and exports; the other joins. Swift: attempt 3's probe, bundle B alone
# (org.vulti.blood.second), under isolate.sb (no way out but this Mac). CORE: prr (Rust, as released) or pr (Blood's in Swift).
E=SCRATCH/mac3/e84; A=SCRATCH/mac3/a3; K=$E/ek; B76=SCRATCH/mac3/e76/wbase; out=$1; d=$2; core=$3
[ ! -e $A/vaults/road84-$(basename $1) ] || { echo "folder is there"; exit 2; }
mkdir -p $out/x $out/log $out/blood $A/vaults/road84-$(basename $out); x=$out/x; l=$out/log
export PATH=$PATH VULTI_NET=l VULTI_KIND=_vbtesta._tcp VULTI_PORT=47833 VULTI_STAMPS=1
blood() { VULTI_XFER=$x VULTI_NAME="Test Mac Blood" timeout 150 $E/vulti-ui walk $out/blood $K/s/$1.blood > $l/$2-blood.log 2>&1; }
swift() { sed "s|	/x/|	$x/|" $K/s/$1.swift > $l/$2-swift.txt; VULTI_PROBE_TYPE=_vbtesta._tcp VULTI_PROBE_GOON=1 VULTI_PROBE_DIR=$A/vaults/road84-$(basename $out) VULTI_PROBE_NAME="Test Mac Swift" VULTI_PROBE_SCRIPT=$l/$2-swift.txt VULTI_PROBE_LIMIT=150 VULTI_BENCH_LIMIT=155 \
  $A/$core/bin/launch /usr/bin/sandbox-exec -D HOME=$HOME -f DEV/Vulti/vulti-blood/reports/handoff/mac/baseline-time/isolate.sb \
  "$A/$core/bin/B/Vulti Blood.app/Contents/MacOS/Vulti Blood" -ApplePersistenceIgnoreState YES -AppleLanguages '(en)' > $l/$2-swift.log 2>&1; }
if [ $d = blood-host ]; then h=blood; g=swift; cp -R $B76/base/. $out/blood/; cp $B76/base/picture.png $x/; blood first 0first; else h=swift; g=blood; cp -R $A/vaults/v2-base/. $A/vaults/road84-$(basename $out)/; cp $A/xfer/picture.png $x/; fi
$h addA 1add & $g addB 1add & wait
$h host 2export & $g guest 2export & wait
$h open 3open; $g open 3open; $h old 4old; $g old 4old
for f in $l/*.log; do echo "$(basename $f): $(grep -cE '^ *[0-9]* *ok  ' $f) ok, $(grep -c FAIL $f) fail"; done; grep -H FAIL $l/*.log | sed "s|$l/||" | cut -c1-220
