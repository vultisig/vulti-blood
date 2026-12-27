#!/bin/bash
# mac.sh cases [part ...] | broken <k>/<n> | residue: the Mac library against vulti-ffi. broken: every n-th of all copies, beginning with the k-th
here=$(cd "$(dirname "$0")" && pwd); . $here/env.sh fork; what=$1; shift; D=$R/maclib; mkdir -p $R/res
[ -d $D ] || git clone -q $REPO $D; cd $D; $B --version > BLOOD_VERSION; L=$R/mac-out; mkdir -p $L; ffi=$D/mac/blood-ffi; J=${JOBS:-3}
gen=$R/tgt/mac/release/vb-mac-cases; [ -x $gen ] || (cd mac/differential && CARGO_TARGET_DIR=$R/tgt/mac cargo build --release --locked -j$J) 2>&1 | tail -1
make() { d=$1; shift; mkdir -p $d; for w in $ffi/for-tests/*/; do [ -d $w ] && set -- "$@" --with $w; done; sh $ffi/build.sh "$@" -o $d > $d/log 2>&1 && cc -O2 -I$d $ffi/test.c $d/libvulti_blood.a -o $d/test -lm -lpthread -ldl; }
case $what in
cases) make $L/own || exit 1; make $L/clang --clang || exit 1; tail -qn1 $L/own/log $L/clang/log; ! cmp -s $L/own/libvulti_blood.a $L/clang/libvulti_blood.a || { echo "the two back ends gave one file"; exit 1; }
 [ $# -gt 0 ] || set -- $(cd $ffi/broken && ls *.txt | sed 's/\.txt$//' | grep -v '^threads$')
 for p in "$@"; do for s in 1 2; do $gen $s 1 $p > $L/cases; for b in own clang; do echo "$p $b seed $s: $($L/$b/test < $L/cases 2>&1 | grep -E 'wrong$|FAILED|trap' | tail -1)" | tee -a $R/res/mac-cases.txt; done; done; done;;
broken) k=${1%/*} n=${1#*/}; i=0; (cd $ffi/broken; for f in *.txt; do [ $f = threads.txt ] || sed "/^#/d;/^$/d;s/^/${f%.txt}@/" $f; done) > $L/list
 while IFS= read -r l; do i=$((i+1)); [ $(( (i-1) % n + 1 )) = $k ] || continue; grep -q "^$i " $R/res/mac-broken.txt 2>/dev/null && continue; room
  p=${l%%@*}; l=${l#*@}; fn=${l%%|*}; l=${l#*|}; f=${l%%|*}; e=${l#*|}; [ -f $L/$p.7 ] || $gen 7 1 $p > $L/$p.7; d=$L/broken$k
  if make $d --edit "$e" "$f"; then $d/test < $L/$p.7 > $d/out 2>&1; w=$(awk -v f=$fn '$1==f{print $6+$7}' $d/out); [ "${w:-0}" -gt 0 ] && r="caught $w wrong" || r=MISSED; else r="NOT BUILT"; fi
  echo "$i $p $fn $r" | tee -a $R/res/mac-broken.txt; done < $L/list;;
residue) VB_CASES=$gen sh $ffi/residue.sh $L > $R/res/mac-residue.txt 2>&1; echo "residue rc=$?" | tee -a $R/res/mac-residue.txt;;   # after cases
esac
