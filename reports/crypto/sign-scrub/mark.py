# The marked copies of sign-patch-or-scrub.md:
#   mark.py <work folder> <blood/>   (<work>/wide/frame-<port>/ holds the patched copy)
import re,sys,shutil,os,glob
S,R=sys.argv[1]+"/",sys.argv[2]+"/"
FRAME={'ecdsa.blood':['sign_prehash']}
HOLD={'p256':{'ecdsa.blood':['sign_prehash','sign_with','drbg_step','sign'],'seam.blood':['vp_sign'],'point.blood':['scalar_into','secret_into','mul_base','add_base_digit','add_affine','times_16'],'mont.blood':['minv','divsteps','mmul','fq_mul']},
'p384':{'ecdsa.blood':['sign_prehash','sign_with','drbg_step','sign'],'seam.blood':['vq_sign'],'point.blood':['scalar_of','secret_of','mul_base','add_affine'],'mont.blood':['minv','divsteps','mmul','qmul','from_mont_n']}}
H4=dict(HOLD['p384']); H4['mont.blood']=H4['mont.blood']+['invert_n','invert_p']
FH={'frost.blood':['sign','Nonces.restore_for_harness'],'scalar.blood':['mul','mont','add','from_canonical','encode'],'seam.blood':['vf_sign','a32','a64']}
def plus(h): 
    h={k:list(v) for k,v in h.items()}; k='ecdsa.blood' if 'ecdsa.blood' in h else 'frost.blood'; h[k].append('sign_frame'); return h
J=[(p,lv,R+p+'/',marks) for p in ('p256','p384') for lv,marks in (('none',{}),('frame',FRAME),('holders',HOLD[p]))]+[('p384','full',R+'p384/',H4),('p256','both',S+'wide/frame-p256/',{'ecdsa.blood':['sign_prehash','sign_frame']}),('p384','both',S+'wide/frame-p384/',{'ecdsa.blood':['sign_prehash','sign_frame']}),
('p256','bothall',S+'wide/frame-p256/',plus(HOLD['p256'])),('p384','bothall',S+'wide/frame-p384/',plus(H4)),
('frost','none',R+'frost/',{}),('frost','patch',S+'wide/frame-frost/',{}),('frost','frame',R+'frost/',{'frost.blood':['sign']}),('frost','holders',R+'frost/',FH),('frost','both',S+'wide/frame-frost/',{'frost.blood':['sign','sign_frame']}),('frost','bothall',S+'wide/frame-frost/',plus(FH))]
for p,lv,src,marks in J:
    d=f'{S}scr/src-{p}-{lv}'; os.makedirs(d,exist_ok=True)
    for f in glob.glob(src+'*.blood'): shutil.copy(f,d)
    n=0
    for f,fs in marks.items():
        L=open(f'{d}/{f}').read().split('\n')
        for fn in fs:
            L=[x for l in L for x in (l.replace('@inline(never) fn','@inline(never)\nfn').split('\n'))]
            at=[i for i,l in enumerate(L) if re.match(r'(pub )?fn '+re.escape(fn)+r'\(',l)]
            if len(at)!=1: print('no',p,lv,f,fn,len(at)); continue
            j=i=at[0]
            while L[j-1].startswith('@'):
                j-=1
                if L[j].startswith(('@inline','@cold')): del L[j]
            L.insert(j,'@scrub'); n+=1
        open(f'{d}/{f}','w').write('\n'.join(L))
    print(p,lv,n)
