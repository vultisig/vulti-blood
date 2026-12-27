#!/bin/zsh
# run.sh ours|apple : the same posted events into the toolkit's secret field or an NSSecureTextField. Lengths only.
set -u
B=SCRATCH/mac3/e33/vb/target/ui-secure; P=SCRATCH/mac3/e33/part5; k=$1; export BLOOD_UI_TEST_PASTEBOARD=vulti-ui-secure-probe
rm -f $P/in; mkfifo $P/in; pid=; stop() { [ -z "$pid" ] || kill $pid 2>/dev/null; rm -f $P/in; }; trap stop EXIT; trap 'exit 1' INT TERM HUP
if [ $k = ours ]; then UISEC_HOOKS=1 UISEC_LIMIT=90 $B/uisec < $P/in > $P/$k.log 2>&1 & pid=$!; else $P/field < $P/in > $P/$k.log 2>&1 & pid=$!; fi
exec 3> $P/in; sleep 2
[ $k = ours ] && { $B/ax $pid focus:AXSecureTextField > /dev/null; sleep 0.5; }
held() { if [ $k = ours ]; then $B/ax $pid tree 2>&1 | grep -oE 'holds [0-9]+ characters, [0-9]+ bytes' | head -1; echo "mask $(printf %s "$1" | perl -0777 -ne 'printf "%02x", ord($_)^0x55 for split //,$_')" >&3; echo scan >&3; echo state >&3; sleep 0.8; tail -2 $P/$k.log
  else echo "mask $(printf %s "$1" | perl -0777 -ne 'printf "%02x", ord($_)^0x55 for split //,$_')" >&3; echo len >&3; sleep 0.3; tail -1 $P/$k.log; fi; }
one() { echo "== $1, by $2"; printf %s "$3" | $P/post $pid $2; sleep 0.6; held "$3"; $P/post $pid cleartext; sleep 0.4; }
one "12 ASCII" units 'Test-1!amber'
one "12 ASCII" keys 'Test-1!amber'
one "12 ASCII" all 'Test-1!amber'
one "20 ASCII" all 'Test-1!amber-lamp-20'
one "12 letters a" units 'aaaaaaaaaaaa'
one "accents and symbols, 9" units 'é✓ñ-Zäß€7'
one "accents and symbols, 9" chars 'é✓ñ-Zäß€7'
one "with an emoji, 10" units 'lamp🔑amber'
one "with an emoji, 10" chars 'lamp🔑amber'
one "e and a combining accent, 9" units $'lampe\u0301ambe'
echo "== after Cmd+A, Delete"; held 'Test-1!amber'
