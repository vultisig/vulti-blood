import re,sys
d=sys.argv[1]; p=d+'/p256_mont.blood'; s=open(p).read()
def fn(n):
    i=s.index('pub fn '+n+'('); j=s.index('\n}\n',i)+3; return s[i:j]
add=''
for n in ('mmul','madd'):
    body=fn(n).replace('pub fn '+n+'(','pub fn '+n+'_kept(',1)
    add+='\n/// '+n+' for a value that is itself secret: leaves no copy. Not for the hot loop.\n@overflow(wrap)\n@scrub\n'+body
s=s.replace('{ mmul(a, md.r2, md) }','{ mmul_kept(a, md.r2, md) }').replace('    mmul(a, one, md)','    mmul_kept(a, one, md)')
s+=add; open(p,'w').write(s)
p=d+'/p256_point.blood'; t=open(p).read(); print(re.findall(r'(?m)^use.*|^import.*',t)[:5])
o='Affine { x: fmul(p.x, zi), y: fmul(p.y, zi), inf: is_zero(p.z) }'; assert o in t
t=t.replace(o,'Affine { x: mmul_kept(p.x, zi, FP), y: mmul_kept(p.y, zi, FP), inf: is_zero(p.z) }'); open(p,'w').write(t)
if d.startswith('p_'):
    p=d+'/p256_ecdsa.blood'; t=open(p).read()
    o='from_mont(mmul(kinv, madd(zm, mmul(rm, xm, FQ), FQ), FQ), FQ)'; assert o in t
    t=t.replace(o,'from_mont(mmul_kept(kinv, madd_kept(zm, mmul_kept(rm, xm, FQ), FQ), FQ), FQ)'); open(p,'w').write(t)
