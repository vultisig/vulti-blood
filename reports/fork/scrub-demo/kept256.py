# scrubbed copies of mmul, madd and mpow for the few places that handle the secret itself
import sys,re
d=sys.argv[1]; p=d+'/shares_p256_mont.blood'; s=open(p).read()
def fn(n):
    i=re.search(r'(?m)^(pub )?fn '+n+r'\(',s).start(); return s[i:s.index('\n}\n',i)+3]
add=''
for n in ('mmul','madd'): add+='\n/// '+n+' for a value that is itself secret. Not for the hot loop.\n@overflow(wrap)\n@scrub\n'+fn(n).replace('fn '+n+'(','fn '+n+'_kept(',1)
for o,n in (('{ mmul(a, md.r2, md) }','{ mmul_kept(a, md.r2, md) }'),('    mmul(a, one, md)','    mmul_kept(a, one, md)')):
    assert o in s,o; s=s.replace(o,n)
open(p,'w').write(s+add)
p=d+'/shares_p256_scalar.blood'; s=open(p).read()
for o,n in (('{ m: madd(a.m, b.m, FQ) }','{ m: madd_kept(a.m, b.m, FQ) }'),('{ m: mmul(a.m, b.m, FQ) }','{ m: mmul_kept(a.m, b.m, FQ) }')):
    assert o in s,o; s=s.replace(o,n)
open(p,'w').write(s)
p=d+'/shares_p256_point.blood'; s=open(p).read(); o='Affine { x: fmul(p.x, zi), y: fmul(p.y, zi), inf: is_zero(p.z) }'; assert o in s
open(p,'w').write(s.replace(o,'Affine { x: mmul_kept(p.x, zi, FP), y: mmul_kept(p.y, zi, FP), inf: is_zero(p.z) }'))
