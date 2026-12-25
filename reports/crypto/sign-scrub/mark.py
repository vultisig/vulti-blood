# The marked copies of sign-patch-or-scrub.md.
import re,sys,shutil,os,glob
S,R=sys.argv[1]+'/',sys.argv[2]+'/'  # work folder (its wide/frame-<curve>/ holds the patched copy), blood/
FRAME={'ecdsa.blood':['sign_prehash']}
HOLD={'p256':{'ecdsa.blood':['sign_prehash','sign_with','drbg_step','sign'],'seam.blood':['vp_sign'],'point.blood':['scalar_into','secret_into','mul_base','add_base_digit','add_affine','times_16'],'mont.blood':['minv','divsteps','mmul','fq_mul']},
'p384':{'ecdsa.blood':['sign_prehash','sign_with','drbg_step','sign'],'seam.blood':['vq_sign'],'point.blood':['scalar_of','secret_of','mul_base','add_affine'],'mont.blood':['minv','divsteps','mmul','qmul','from_mont_n']}}
for p in ('p256','p384'):
    for lv,marks in (('none',{}),('frame',FRAME),('holders',HOLD[p]),('patch',{})):
        d=f'{S}scr/src-{p}-{lv}'; os.makedirs(d,exist_ok=True)
        for f in glob.glob((f'{S}wide/frame-{p}/' if lv=='patch' else R+p+'/')+'*.blood'): shutil.copy(f,d)
        n=0
        for f,fs in marks.items():
            L=open(f'{d}/{f}').read().split('\n')
            for fn in fs:
                at=[i for i,l in enumerate(L) if re.match(r'(pub )?fn '+fn+r'\(',l)]
                if len(at)!=1: print('no',p,f,fn,len(at)); continue
                i=at[0]; j=i
                while L[j-1].startswith('@'):
                    j-=1
                    if L[j].startswith(('@inline','@cold')): del L[j]; i-=1
                L.insert(j,'@scrub'); n+=1
            open(f'{d}/{f}','w').write('\n'.join(L))
        print(p,lv,n,'marked')
