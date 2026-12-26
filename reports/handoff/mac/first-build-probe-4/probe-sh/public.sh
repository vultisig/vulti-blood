#!/bin/zsh
# public.sh: the ONE approved run through tc301a.ipn.dev. Unmodified Blood tailcat (pr), test vault, relay only. Refuses to run twice.
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4; N=$S/runs/PUBLIC-RUN-SPENT; a=; b=; m=
[ -e $N ] && { echo "spent already"; exit 9; }
stop(){ for p in $a $b $m; do kill -TERM $p 2>/dev/null; done; }; trap stop EXIT; trap 'stop; exit 4' INT TERM HUP
unset SSL_CERT_FILE VULTI_PROBE_GOON
export SB=$S/isolate-public.sb PR=pr TS_DEBUG_NEVER_DIRECT_UDP=1
n=$(sandbox-exec -D HOME=$HOME -f $SB $S/rt/r | awk '/^system/{print $5}'); echo "roots in the sandbox: $n"; [ "$n" = 157 ] || exit 5
cmp $S/tc-blood/libtailcat.a $S/pr/work-app/bindings/ios/CTailcat.xcframework/macos-arm64_x86_64/libtailcat_macos.a || exit 6
rm -f $S/xfer/pair.png $S/xfer/unlockm.png; rm -rf $S/vaults/zA $S/vaults/zB; cp -cR $S/vaults/v2-base $S/vaults/zA
mkdir -p $S/map301; python3 -c 'import json,sys; json.dump({"Regions":{"301":json.load(open(sys.argv[1]))}}, open(sys.argv[2],"w"))' $S/../tc/tc-mac/region.json $S/map301/derpmap.json
python3 -m http.server 64301 --bind 127.0.0.1 --directory $S/map301 >/dev/null 2>&1 & m=$!; sleep 1
export VULTI_PROBE_MAP=http://127.0.0.1:64301/derpmap.json; curl -s -m 3 $VULTI_PROBE_MAP | grep -o 'tc30[0-9]a.ipn.dev' | sort | uniq -c
date > $N; echo "load $(sysctl -n vm.loadavg)"
VULTI_PROBE_TYPE=_vbtesta._tcp $S/probe/run.sh public-A zA $S/scripts/publicA.txt A 120 >/dev/null & a=$!
VULTI_PROBE_TYPE=_vbtestb._tcp $S/probe/run.sh public-B zB $S/scripts/publicB.txt B 120 >/dev/null & b=$!; wait $a; wait $b
