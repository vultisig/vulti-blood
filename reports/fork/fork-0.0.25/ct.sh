#!/bin/bash
# ct.sh [primitive ...]: secrets under valgrind (four builds each), and the search of the stack after signing
here=$(cd "$(dirname "$0")" && pwd); . $here/env.sh fork; D=$R/ports-own; W=$R/ct; O=$R/res/ct; mkdir -p $W $O; cd $D
[ $# -gt 0 ] || set -- keys mlkem mldsa frost p256 p384
for p in "$@"; do room; sh harness/ct/check.sh $p $W > $O/$p.check 2>&1; echo "check $p rc=$? $(tail -1 $O/$p.check | cut -c1-200)" | tee -a $R/res/ct.txt
 case $p in frost|p256|p384) sh harness/ct/residue.sh $p $W > $O/$p.residue 2>&1; echo "residue $p rc=$? $(tail -1 $O/$p.residue | cut -c1-200)" | tee -a $R/res/ct.txt;; esac; done
