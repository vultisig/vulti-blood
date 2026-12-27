#!/bin/zsh
# record.sh BINARY OUT : the six runs, swift.txt in OUT, then the screen (counts only, no value printed).
set -u
B=DEV/Vulti/vulti-blood; mkdir $2 || exit 2
for w in two-device add-device key-change rename signing-root one-device; do
  /usr/bin/sandbox-exec -D HOME=$HOME -f $B/reports/handoff/mac/baseline-time/isolate.sb $1 --$w > $2/$w.log 2>&1; echo "$w: exit $?"; done
grep -h '^WIRE' $2/*.log > $2/swift.txt; wc -l $2/swift.txt
python3 -I - $2/swift.txt <<'PY'
import re, sys
v = re.findall(r"'([^']*)'", open(sys.argv[1], encoding="utf-8").read())
long = [x for x in v if len(x) > 24]
key = [x for x in v if re.search(r"[0-9a-fA-F]{32,}|[A-Za-z0-9+/_-]{22,}", x)]  # anywhere in the value, not only the whole of it
print(f"quoted values {len(v)}, over 24 characters {len(long)}, like base64 or hex of 16 bytes {len(key)}")
PY
# only if both are 0 (or plainly test names; else on a copy with them replaced): $B/blood/ui_app/scripts/wire/compare.py $2/swift.txt $B/reports/handoff/mac/ui/screens-c/blood.txt
