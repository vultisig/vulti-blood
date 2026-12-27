#!/bin/bash
# ports.sh <own|clang> <port ...>: each port's library and its whole harness beside the Rust. One line each into $R/res/ports.txt
here=$(cd "$(dirname "$0")" && pwd); . $here/env.sh fork; b=$1; shift; D=$R/ports-$b; mkdir -p $D $R/res
[ $b = clang ] && export BLOOD_RELEASE_CC=clang
(cd $REPO && git archive HEAD) | tar x -C $D; cd $D; $B --version > BLOOD_VERSION; git -C $REPO log -1 --format='%h' > $R/res/of
for m in "$@"; do room; s=$(date +%s)
 sh harness-$m/build-blood.sh > $R/res/$b-$m.build 2>&1 || { echo "$b $m BUILD FAILED $(tail -2 $R/res/$b-$m.build | tr '\n' ' ')" | tee -a $R/res/ports.txt; continue; }
 (cd harness-$m; CARGO_TARGET_DIR=$R/tgt/$m VB_REQUIRE_BLOOD=1 cargo test --locked --release --no-fail-fast -- --nocapture --test-threads 3) > $R/res/$b-$m.test 2>&1; r=$?
 echo "$b $m rc=$r lib=$(cat $(find target/m-$m \( -name '*.a' -o -name '*.so' \) -not -path '*/deps/*' | sort | head -1) | sha256sum | cut -c1-16) $(($(date +%s)-s))s $(grep -E '^test result' $R/res/$b-$m.test | awk '{p+=$4;f+=$6;g+=$8} END{print p" passed "f" failed "g" ignored"}'); $(python3 -I $here/../upstream-0.0.23/count.py $R/res/$b-$m.test)" | tee -a $R/res/ports.txt
done
