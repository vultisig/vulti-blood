#!/bin/bash
# main4.sh <label> <prefix>: the four harnesses main changed after the proof's base, on main itself and on the branch
. /opt/vt/env.sh
export VA_PERCENT=5 VCO_PERCENT=5 VE_PERCENT=5 VK3_PERCENT=5 VPK_PERCENT=5 VPR_PERCENT=5 VP_PERCENT=5 VQ_PERCENT=5 VR_PERCENT=5 VS3_PERCENT=5 VSH_PERCENT=5 VS_PERCENT=5 VUN_PERCENT=5 VV_PERCENT=5 VY_PERCENT=5
label=$1; H=$2; S=$SCRATCH; out=$S/main4-$label; rm -rf $out; mkdir -p $out
cd /home/user/vulti-blood
for n in frost mldsa mlkem keys; do
  timeout 1800 sh ${H}$n/build-blood.sh >$out/$n.log 2>&1; b=$?
  if [ $n = keys ]; then ts=$(cd ${H}keys && ls tests/*.rs | sed 's#tests/##; s#\.rs##'); else ts=ALL; fi
  for t in $ts; do
    if [ $t = ALL ]; then a="--no-fail-fast"; else a="--test $t"; fi
    ( cd ${H}$n && timeout 2400 cargo test --locked $a >>$out/$n.log 2>&1; echo "$n/$t blood=$b tests rc=$?" >>$out/summary )
  done
  grep -E '^test .* \.\.\. ' $out/$n.log | sed -E 's/ \.\.\. (ok|FAILED|ignored).*/ \1/' | sort >$out/tests-$n.txt
  echo "$n $(grep -E '^test result' $out/$n.log | sed -E 's/.* ([0-9]+) passed; ([0-9]+) failed; ([0-9]+) ignored.*/\1 \2 \3/' | awk '{p+=$1;f+=$2;i+=$3} END{print p+0, f+0, i+0}')" >>$out/summary
done
[ -f ${H}mldsa/guards.sh ] && { timeout 900 sh ${H}mldsa/guards.sh >$out/guards.log 2>&1; echo "mldsa/guards.sh rc=$? | $(tail -1 $out/guards.log | cut -c1-120)" >>$out/summary; }
echo DONE >>$out/summary
