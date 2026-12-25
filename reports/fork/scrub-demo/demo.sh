. /tmp/claude-0/s/624822273889/scratchpad/scrub/env.sh; unset BLOOD_DB
export BLOOD_CACHE_DIR=$O/cache BLOOD_STD_STORE=$O/std-store
P=$S/probe; cd $S
bld(){ rm -f $S/$1/lib.a $S/$1/run; (cd $S/$1 && $O/blood-dev build . --release --emit staticlib --emit-header $S/$1/v.h -o $S/$1/lib.a) > $S/$1.blog 2>&1 || { echo "BUILD FAIL $1"; tail -20 $S/$1.blog; }; }
v(){ rm -rf $S/$2; cp -r $S/$1 $S/$2; }
mark(){ # dir file fnpattern : put @scrub on the line above `pub fn X(`/`fn X(`, dropping an adjacent @inline(never)
python3 - "$@" <<'PY'
import sys,re
d,f=sys.argv[1:3]; p=d+'/'+f; L=open(p).read().split('\n')
for n in sys.argv[3:]:
    i=next(k for k,l in enumerate(L) if re.match(r'(pub )?fn '+re.escape(n)+r'\(',l))
    j=i-1
    while (L[j] or '').startswith('@'):
        L[j]=re.sub(r'@inline(\(\w+\))?\s*','',L[j]) or None; j-=1
    L.insert(i,'@scrub'); L=[l for l in L if l is not None]
open(p,'w').write('\n'.join(L))
PY
}
srun(){ clang $P/res_seal.o $S/$1/lib.a -lpthread -lm -ldl -o $S/$1/run || return; echo "== $1"; python3 $P/case.py $S/$1 seal $S/$1/run && for o in seal open_secret open_x open_shared public_of_secret random_scalar deal sum interpolate; do $S/$1/run $S/$1/case $S/$1/needles $o; done; }
prun(){ clang $P/res_pk.o $S/$1/lib.a -lpthread -lm -ldl -o $S/$1/run || return; echo "== $1"; python3 $P/case.py $S/$1 passkey $S/$1/run && $S/$1/run $S/$1/case $S/$1/needles assert; }
