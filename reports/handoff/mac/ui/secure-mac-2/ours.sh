#!/bin/zsh
# ours.sh TEXTS units|all : the toolkit's secure probe, searched from outside: held, 2 s after Lock, 25 s after. Counts only.
set -u
L=SCRATCH/mac3/e33/left; X=SCRATCH/mac3/e33/vb/target/ui-secure/ax; P=SCRATCH/mac3/e33/part5/post
export LEFT_WHERE=1 LC_ALL=en_US.UTF-8 BLOOD_UI_TEST_PASTEBOARD=vulti-ui-secure-probe
T=$1 how=$2; get() { grep "^$1	" $T | cut -f2-; }
rm -f $L/in; mkfifo $L/in; pid=; stop() { [ -z "$pid" ] || kill $pid 2>/dev/null; rm -f $L/in; }; trap stop EXIT; trap 'exit 1' INT TERM HUP
UISEC_HOOKS=1 UISEC_LIMIT=120 $L/uisec-gta < $L/in > $L/ours.log 2>&1 & pid=$!
exec 3> $L/in; sleep 2
search() { echo "-- $1"; $X $pid tree 2>&1 | grep -oE 'holds [0-9]+ characters, [0-9]+ bytes, locked [0-9]+ times' | head -1; $L/left2 $pid $L/uisec-gta < $T; }
search "before anything is typed"
if [ -n "$(get username)" ]; then $X $pid focus:AXTextField > /dev/null; sleep 0.5; get username | tr -d '\n' | $P $pid $how; sleep 0.4; fi
$X $pid focus:AXSecureTextField > /dev/null; sleep 0.5; get password | tr -d '\n' | $P $pid $how; sleep 0.5
if [ -n "${REVEAL:-}" ]; then echo "cmd 7" >&3; sleep 0.6; echo "cmd 1" >&3; sleep 0.6; fi
search "held"
echo "cmd 4" >&3; sleep 2; search "2 s after Lock"
sleep 23; search "25 s after Lock"
