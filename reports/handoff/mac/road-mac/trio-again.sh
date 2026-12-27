#!/bin/sh
# one.sh OUT SCRIPTS GROUP...: trio.sh's groups by the network, each line with its time
out=$1; S=$2; shift 2; mkdir -p $out/log; cd $out
one() { mkdir -p "$1/$3"; { VULTI_XFER=$PWD/$1 VULTI_NAME=$2 timeout 90 "$APP" walk "$1/$3" "$S/$4.txt" 2>&1 || true; } | python3 -u $E/ts.py > "log/$4.txt"; }
for g; do { one $g "Mac A" a "$g"A & one $g "Phone B" b "$g"B & one $g "Phone C" c "$g"C & wait; } & done; wait
grep -H FAIL log/*.txt; true
