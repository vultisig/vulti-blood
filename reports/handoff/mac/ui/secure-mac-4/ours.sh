#!/bin/zsh
# ours.sh b|d|run3 : the toolkit's secure probe (d07d9792), one event for the whole made-up text, searched from outside. Counts only.
#  b: no field has the focus.   d: into the secret field; after Lock 20 more keys of a letter each, then one event of 20 spaces.
set -u; L=${0:A:h}; cd $L; P=$L/post; T=$L/texts-pw; k=$1
export LEFT_WHERE=1 LC_ALL=en_US.UTF-8 BLOOD_UI_TEST_PASTEBOARD=vulti-ui-secure-probe
rm -f in; mkfifo in; pid=; stop() { [ -z "$pid" ] || kill $pid 2>/dev/null; rm -f in; }; trap stop EXIT; trap 'exit 1' INT TERM HUP
UISEC_HOOKS=1 UISEC_LIMIT=120 $L/uisec-gta < in > $k.log 2>&1 & pid=$!
exec 3> in; sleep 2
search() { echo "-- $1"; $L/ax $pid tree 2>&1 | grep -oE 'holds [0-9]+ characters, [0-9]+ bytes, locked [0-9]+ times' | head -1; $L/left2 $pid $L/uisec-gta < $T; }
search "before anything is posted"
[ $k = b ] || { $L/ax $pid focus:AXSecureTextField > /dev/null; sleep 0.5; }
echo state >&3; sleep 0.3; echo "   focus: $(tail -1 $k.log)"
cut -f2- $T | tr -d '\n' | $P $pid all; sleep 0.5
search "held (b: posted)"
echo "cmd 4" >&3; sleep 2; search "2 s after Lock"
if [ $k = d ]; then
 printf qqqqqqqqqqqqqqqqqqqq | $P $pid units; sleep 0.5; search "after 20 more keys of one letter each"
 printf '                    ' | $P $pid all; sleep 0.5; search "after one more event of 20 spaces"
else sleep 23; search "25 s after Lock"; fi
