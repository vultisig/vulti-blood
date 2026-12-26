#!/bin/zsh
# insync.sh KIND MODE RUN: one in-app unlock and sync over tailcat from the same paired vaults; prints one line
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4; k=$1; m=$2; n=$3; N=is-$k-$m-$n
[ $m = relay ] && export RELAYONLY=1
rm -f $S/xfer/unlockm.png; rm -rf $S/vaults/sA $S/vaults/sB; cp -cR $S/vaults/paired-A $S/vaults/sA; cp -cR $S/vaults/paired-B $S/vaults/sB
L=$(sysctl -n vm.loadavg | awk '{print $2}')
$S/probe/pairtc.sh $k $N sA $S/scripts/unlockAm.txt sB $S/scripts/unlockBm.txt 60 > /dev/null
python3 - $S/runs/$N-A.log $S/runs/$N-B.log $k $m $n $L <<'P'
import re,sys
a,b=[open(p).read().split('\n') for p in sys.argv[1:3]]
def base(l): return int(re.search(r'at (\d+) started',l[0]).group(1))
def at(l,pat,nth=0):
    h=[x for x in l if pat in x and re.match(r' *\d+  ',x)]
    return base(l)+int(h[nth].split()[0]) if len(h)>nth else None
def g(l,p):
    m=[re.search(p,x) for x in l]; m=[x.group(1) for x in m if x]; return m
d=lambda x,y: '-' if x is None or y is None else y-x
f=sum('  FAIL' in x or 'STOPPED BY' in x for x in a+b)
print(*sys.argv[3:6],'load',sys.argv[6],'| connected',g(b,r'connected over tailcat, (\d+) ms'),'path at unlock',g(b,r'linked Test Mac A \((\w+)\)')[:1],'later',g(a,r'linked Test Mac B \((\w+)\)')[-1:],
 '| code read to B unlocked',d(at(b,'drop unlockm'),at(b,'wait unlocked')),'| A saves to B has it',d(at(a,'press Save'),at(b,'waitentries 3')),'| B saves to A has it',d(at(b,'press Save'),at(a,'waitentries 4')),'| B edits to A has it',d(at(b,'press Save',1),at(a,'waitentry copper')),'| fails',f)
P
