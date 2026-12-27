#!/bin/zsh
# auto.sh HARNESS OUT : one --auto run; from its "Bonjour" line on, 5 s of dns-sd on _vbharness._tcp alone
H=$1; O=$2; mkdir -p $O
TMPDIR=$O/ timeout 240 $H --auto > $O/harness.log 2>&1 & h=$!
for i in {1..2000}; do grep -q -- '-- automatic sync: Bonjour' $O/harness.log && break; kill -0 $h 2>/dev/null || break; sleep 0.05; done
date '+browse from %T' > $O/browse.txt
dns-sd -B _vbharness._tcp >> $O/browse.txt 2>&1 & d=$!
for i in 1 2 3 4 5; do p=$(pgrep -P $h | head -1); lsof -nP -a -p ${p:-$h} -iTCP -iUDP 2>/dev/null | awk 'NR>1{print $5,$8,$9,$10}' >> $O/sockets.txt; echo -- >> $O/sockets.txt; sleep 0.9; done
kill $d; date '+browse to %T' >> $O/browse.txt
wait $h; echo "harness exit $?"
