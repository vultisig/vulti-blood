#!/bin/sh
# check-exe.sh <compiler dir> <out dir>: both crashes, both back ends: the stripped program crashes, the
# symbol file gives function and line. Then two broken inputs that must be refused.
set -eu; V=$1; here=$(cd "$(dirname "$0")" && pwd); O=$2
sh "$here/probe/build.sh" "$V" "$O" 2>&1 | grep -c '^ok' | grep -qx 4
cd "$O"; good=0
for c in own clang; do
  llvm-objcopy --only-keep-debug $c.sym $c.debug; llvm-objcopy --strip-all $c.sym $c.ship
  for case in "none|139|read_bad_pointer|main.blood:12|main.blood:18" "a|101|read_past_end|main.blood:7|main.blood:17"; do
    IFS='|' read -r arg rc fn line caller <<E
$case
E
    [ $arg = none ] && arg=
    got=0; ./$c.ship $arg 2>$c.$rc.txt || got=$?
    [ $got = $rc ]
    python3 -I "$here/symbolize.py" $c.debug $c.ship $c.$rc.txt > $c.$rc.sym
    grep -q "^#0 .*$fn.*$line" $c.$rc.sym && grep -q "^#1 .*middle.*$caller" $c.$rc.sym && good=$((good+1))
  done
done
echo "resolved: $good of 4"
bad=0
# the other back end's symbol file (another build id), and a release without --symbols as the symbol file
for wrong in clang.debug own.plain; do
  python3 -I "$here/symbolize.py" $wrong own.ship own.101.txt > wrong.txt 2>/dev/null &&
    grep -q "^#0 .*read_past_end.*main.blood:7" wrong.txt || bad=$((bad+1))
done
echo "broken refused or wrong: $bad of 2"
for c in own clang; do echo "$c: plain $(stat -c%s $c.plain), --symbols $(stat -c%s $c.sym), shipped (stripped) $(stat -c%s $c.ship), symbol file $(stat -c%s $c.debug)"
  echo "$c build id: $(readelf -n $c.ship 2>/dev/null | awk '/Build ID/{print $3}') / $(readelf -n $c.debug 2>/dev/null | awk '/Build ID/{print $3}')"; done
[ $good = 4 ] && [ $bad = 2 ]
