#!/bin/bash
# show.sh RULES-REGEX [N]
T=/Users/dev/Dev/Vulti/vulti-blood/target/m-smallrules
for p in ${PAIRS:-"kt-base/kt-on" "sw-base/sw-on" "kt-on/sw-on"}; do a=${p%/*}; b=${p#*/}; $T/release/rules diff $T/cases $T/$a $T/$b ${2:-4} > $T/d-$a-$b; echo "##### $a $b"; python3 - "$T/d-$a-$b" "$1" <<'P'
import re,sys
def dec(l):
    l=re.sub(r'(?<![0-9a-zA-Z.])((?:[0-9a-f]{2})+)(?![0-9a-zA-Z.])',lambda m: ascii(bytes.fromhex(m[1]).decode('utf8','replace'))[1:-1].replace(' ','_') if len(m[1])>1 else m[1],l)
    return l
on=False
for l in open(sys.argv[1]):
    if not l.startswith(' '): on=re.match(sys.argv[2],l)
    if not l.startswith('    '): print(l.rstrip())
    elif on: print(dec(l.rstrip())[:500])
P
done
