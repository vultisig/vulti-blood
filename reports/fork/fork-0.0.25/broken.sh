#!/bin/bash
# broken.sh <port ...>: a port's broken copies on this compiler, by its own list; every one must be caught. Into $R/res/broken-<port>.txt
here=$(cd "$(dirname "$0")" && pwd); . $here/env.sh fork; D=$R/ports-own; cd $D
# Members of the workspace: merge, device, totp have broken.txt for scripts/broken.py; totp also its own list, device and vaults crypto-seam's. After ports.sh own
members() ( export CARGO_PROFILE_RELEASE_LTO=off CARGO_TARGET_DIR=$R/tgt/own-workspace JOBS=${JOBS:-2}; n=0
 if [ -f harness-$m/broken.txt ]; then T=$(cargo test --offline --locked --release --no-run -p vb-$m --tests 2>&1 | sed -n 's/.*Executable tests.*(\(.*\))$/\1/p'); [ -n "$T" ] || { echo "no test programs"; exit 1; }
  python3 -I scripts/broken.py $m $W/txt $T || n=1; fi
 [ ! -f harness-$m/broken.py ] || { python3 -I harness-$m/broken.py $W/py $D || n=1; }
 case $m in device|vaults) python3 -I crypto-seam/tools/broken.py $W/seam $m || n=1;; esac; exit $n )
for m in "$@"; do room; o=$R/res/broken-$m.txt; W=$R/broken/$m; mkdir -p $W
 [ $m != sync ] || cp -R harness-ct $W/   # its list copies the harness here, whose src/bin/secrets.rs takes ../harness-ct/heap.rs
 if [ -f harness-$m/tools/broken.py ]; then case $m in pairing|seal) a=;; *) a=0/1;; esac; python3 -I harness-$m/tools/broken.py $W $a > $o 2>&1; r=$?
 elif [ -f harness-$m/broken.txt ] || [ $m = vaults ]; then members > $o 2>&1; r=$?
 elif [ -f harness-$m/broken.py ]; then python3 -I harness-$m/broken.py $W > $o 2>&1; r=$?
 elif [ -f harness-$m/broken.sh ]; then sh harness-$m/broken.sh $W > $o 2>&1; r=$?
 elif [ -f harness-$m/broken-copies.sh ]; then bash harness-$m/broken-copies.sh $W > $o 2>&1; r=$?
 else echo "$m: no list of its own in tools/ or broken.sh, see its README"; continue; fi
 echo "$m rc=$r; $(tail -1 $o | cut -c1-160)" | tee -a $R/res/broken.txt
done
