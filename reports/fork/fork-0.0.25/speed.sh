#!/bin/bash
# speed.sh <folder> <name>=<blood> ... : the Mac library's calls beside vulti-ffi, one library for each compiler and back end, timed in turns.
# On a machine that does nothing else. ROUNDS (3), ROW (part of a row's name). A table of medians of Blood's time over the Rust's, into <folder>/table.md;
# a row is marked where the last compiler is slower than the first by more than 0.05 and by more than the first one's own spread.
set -eu; here=$(cd "$(dirname "$0")" && pwd); O=$1; shift; mkdir -p $O; O=$(cd $O && pwd); D=$O/src; names=
. $here/env.sh fork; [ -d $D ] || git clone -q $REPO $D; ln -sfn $D/mac/differential $O/diff
for p in "$@"; do n=${p%%=*} b=${p#*=}; names="$names $n"; mkdir -p $O/bin-$n; ln -sfn $b $O/bin-$n/blood
 for e in own clang; do L=$O/$n-$e; [ -x $L/speed ] && continue; mkdir -p $L
  s=$(dirname $b)/std-store; ( [ -d $s ] && export BLOOD_STD_STORE=$s || unset BLOOD_STD_STORE; export BLOOD_CACHE_DIR=$O/cache-$n PATH=$O/bin-$n:$PATH HOME=$O/home-$n VB_BLOOD=$($b --version | sed 's/^blood \([0-9.]*\).*/\1/')
   mkdir -p $HOME; f=; [ $e = clang ] && f=--clang; sh $D/mac/blood-ffi/build.sh $f -o $L > $L/log 2>&1 ) || { echo "BUILD FAILED $n $e"; tail -5 $L/log; exit 1; }
  cc -O2 -c -I$L $D/mac/differential/speed/shim.c -o $L/shim.o; rm -f $L/libspeed_shim.a; ar rcs $L/libspeed_shim.a $L/shim.o; h=$(cat $L/libvulti_blood.a $L/shim.o | sha256sum | cut -c1-16)
  (cd $D/mac/differential; CARGO_TARGET_DIR=$O/tgt cargo rustc --release --locked --example speed -- --cfg speed --cfg "lib=\"$h\"" -L $L -l static=speed_shim -l static=vulti_blood -l m) > $L/cargo 2>&1 || { tail -5 $L/cargo; exit 1; }
  cp $O/tgt/release/examples/speed $L/speed; echo "built $n $e, library $(sha256sum < $L/libvulti_blood.a | cut -c1-16)"; done; done
[ "${BUILD_ONLY:-}" ] && exit 0
rm -f $O/*.run*; for r in $(seq 1 ${ROUNDS:-3}); do for e in own clang; do for n in $names; do $O/$n-$e/speed ${ROW:-} > $O/$n-$e.run$r 2> $O/$n-$e.err$r; done; done; done
python3 -I - $O $names <<'P' | tee $O/table.md
import sys,glob,re,statistics as st
O,names=sys.argv[1],sys.argv[2:]
def read(n,e):
    t={}
    for f in sorted(glob.glob(f'{O}/{n}-{e}.run*')):
        for l in open(f):
            c=[x.strip().strip('*') for x in l.split('|')]
            if len(c)>4 and re.fullmatch(r'[\d.]+',c[4] or 'x'): t.setdefault(c[1],[]).append(float(c[4]))
    return t
T={(n,e):read(n,e) for n in names for e in('own','clang')}
print('| Row |',' | '.join(f'{n}, {e}' for e in('own','clang') for n in names),'| |'); print('|---|'+'---|'*(2*len(names)+1))
for row in T[names[0],'own']:
    out=[];mark=[]
    for e in('own','clang'):
        v=[T[n,e].get(row,[]) for n in names]
        out+=[f'{st.median(x):.2f}' if x else '-' for x in v]
        if v[0] and v[-1] and st.median(v[-1])-st.median(v[0])>max(.05,max(v[0])-min(v[0])): mark.append('slower, '+e)
        if v[-1] and st.median(v[-1])>1: mark.append('over 1.00, '+e)
    print(f'| {row} |',' | '.join(out),'|','; '.join(mark),'|')
P
