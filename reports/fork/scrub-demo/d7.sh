. /tmp/claude-0/s/624822273889/scratchpad/scrub/demo.sh; set +e
v p_mids p_fin; python3 - <<'P'
p='p_fin/p256_mont.blood'; s=open(p).read()
i=s.index('fn mpow('); j=s.index('\n}\n',i)+3
b=s[i:j].replace('fn mpow(','fn mpow_kept(').replace('mmul(','mmul_kept(').replace('msqr(r, md)','mmul_kept(r, r, md)')
s+='\n@scrub\n'+b+'\n/// 1 / a for a secret a.\n@scrub\npub fn minv_kept(a: [u64; 4], md: Modulus) -> [u64; 4] { mpow_kept(a, md.m2, md) }\n'
open(p,'w').write(s)
p='p_fin/p256_ecdsa.blood'; t=open(p).read(); assert 'minv(km, FQ)' in t; open(p,'w').write(t.replace('minv(km, FQ)','minv_kept(km, FQ)'))
P
bld p_fin; prun p_fin
