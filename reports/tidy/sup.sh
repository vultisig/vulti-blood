#!/bin/bash
# sup.sh <label> <prefix>: what the plain run could not finish: keys test by test (one target is Mac-only), the two slow picture harnesses in release
. /opt/vt/env.sh
label=$1; H=$2; S=$SCRATCH; out=$S/sup-$label; rm -rf $out; mkdir -p $out
cd /home/user/vulti-blood
( cd ${H}keys && for t in tests/*.rs; do n=$(basename $t .rs); timeout 1200 cargo test --locked --test $n >$out/keys-$n.log 2>&1; echo "keys/$n rc=$? $(grep -E '^test result' $out/keys-$n.log | sed -E 's/.* ([0-9]+) passed; ([0-9]+) failed; ([0-9]+) ignored.*/\1 \2 \3/' | paste -sd' ')"; done ) >>$out/summary
for p in picture_gallery picture_key; do timeout 2400 cargo test --release -p vb-$p --no-fail-fast --locked >$out/$p.log 2>&1; echo "$p(release) rc=$? $(grep -E '^test result' $out/$p.log | sed -E 's/.* ([0-9]+) passed; ([0-9]+) failed; ([0-9]+) ignored.*/\1 \2 \3/' | awk '{p+=$1;f+=$2;i+=$3} END{print p+0, f+0, i+0}')" >>$out/summary
  grep -E '^test .* \.\.\. ' $out/$p.log | sed -E 's/ \.\.\. (ok|FAILED|ignored).*/ \1/' | sort >$out/tests-$p.txt; done
echo DONE >>$out/summary
