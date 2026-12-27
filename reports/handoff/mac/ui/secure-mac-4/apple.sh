#!/bin/zsh
# apple.sh : the same event into an NSSecureTextField alone; emptied by Cmd+A, Delete. Counts only.
set -u; L=${0:A:h}; cd $L; P=$L/post; T=$L/texts-pw
export LEFT_WHERE=1 LC_ALL=en_US.UTF-8
rm -f in2; mkfifo in2; pid=; stop() { [ -z "$pid" ] || kill $pid 2>/dev/null; rm -f in2; }; trap stop EXIT; trap 'exit 1' INT TERM HUP
$L/field-gta < in2 > a.log 2>&1 & pid=$!
exec 3> in2; sleep 2
search() { echo "-- $1"; echo len >&3; sleep 0.3; tail -1 a.log | grep -oE 'holds [0-9]+ characters.*'; $L/left2 $pid $L/field-gta < $T; }
search "before anything is posted"
cut -f2- $T | tr -d '\n' | $P $pid all; sleep 0.5; search "held"
$P $pid cleartext; sleep 2; search "2 s after it was emptied"; sleep 23; search "25 s after it was emptied"
