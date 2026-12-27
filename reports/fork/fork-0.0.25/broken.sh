#!/bin/bash
# broken.sh <port ...>: a port's broken copies on this compiler, by its own list; every one must be caught. Into $R/res/broken-<port>.txt
here=$(cd "$(dirname "$0")" && pwd); . $here/env.sh fork; D=$R/ports-own; cd $D
for m in "$@"; do room; o=$R/res/broken-$m.txt; W=$R/broken/$m; mkdir -p $W
 if [ -f harness-$m/tools/broken.py ]; then case $m in pairing|seal) a=;; *) a=0/1;; esac; python3 -I harness-$m/tools/broken.py $W $a > $o 2>&1; r=$?
 elif [ -f harness-$m/broken.py ]; then python3 -I harness-$m/broken.py $W > $o 2>&1; r=$?
 elif [ -f harness-$m/broken.sh ]; then sh harness-$m/broken.sh $W > $o 2>&1; r=$?
 elif [ -f harness-$m/broken-copies.sh ]; then bash harness-$m/broken-copies.sh $W > $o 2>&1; r=$?
 else echo "$m: no list of its own in tools/ or broken.sh, see its README"; continue; fi
 echo "$m rc=$r; $(tail -1 $o | cut -c1-160)" | tee -a $R/res/broken.txt
done
