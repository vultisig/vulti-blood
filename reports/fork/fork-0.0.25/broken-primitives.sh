#!/bin/bash
# broken-primitives.sh: every broken copy of the 7 primitives, the sound library first as control ("sound-..." must pass, all others must fail). After ports.sh own
here=$(cd "$(dirname "$0")" && pwd); . $here/env.sh fork; W=$R/brk O=$R/res/brk; mkdir -p $W $O; cd $R/ports-own
export VP_PERCENT=2 VQ_PERCENT=2 VD_SCALE=2 VF_SCALE=0.02 VK_CASES=2000 VX_CASES=4000 MLKEM_N=2000 VB_REQUIRE_BLOOD=1 CARGO_PROFILE_RELEASE_LTO=off
python3 -I harness-ct/tools/broken.py $PWD $W > $O/build.txt 2>&1; echo "built $(grep -c ' built' $O/build.txt), not: $(grep -v ' built' $O/build.txt | head -5)"
one(){ p=$1 n=$2 l=$3; (cd harness-$p; VK_BLOOD_LIB_DIR=$l VB_MLKEM_LIB_DIR=$l VD_BLOOD_LIB_DIR=$l VF_BLOOD_LIB_DIR=$l VP_BLOOD_LIB_DIR=$l VQ_BLOOD_LIB_DIR=$l VX_BLOOD_LIB_DIR=$l CARGO_TARGET_DIR=$W/tgt-$p cargo test --locked --release --no-fail-fast -- --nocapture --test-threads 2) > $O/$n.txt 2>&1; r=$?
 echo "$n rc=$r tests passed $(grep -E '^test result' $O/$n.txt | awk '{p+=$4;f+=$6} END{print p" failed "f}') | $(grep -E 'panicked|mismatch' $O/$n.txt | grep -vE 'mismatches:? 0' | head -1 | cut -c1-160)"; }
for p in xchacha mlkem mldsa frost p256 p384 keys; do
 S=$W/sound-$p; mkdir -p $S; L=$(find target/m-$p -name '*.a' -not -path '*/deps/*'); [ $p = keys ] && L=target/m-keys/blood-test/libvk_keys_test.a; cp $L $S/; one $p sound-$p $S
 for d in $W/$p-*/lib; do one $p $(basename $(dirname $d)) $d; done
done
