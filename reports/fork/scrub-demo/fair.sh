. /tmp/claude-0/s/624822273889/scratchpad/scrub/demo.sh >/dev/null; . /home/user/wt/p.env; use all; O=/home/user/wt/all-out; S=/tmp/claude-0/s/624822273889/scratchpad/scrub; R=/tmp/claude-0/s/624822273889/scratchpad/regs; cd $S
rm -rf f_*; cp -r s_mid f_s; cp -r cs_mid2 f_c; cp -r $R/middle f_p; for x in f_s f_c f_p; do rm -rf $x/.blood; cp -r $x ${x}0; sed -i 's/@scrub//' ${x}0/*.blood; python3 - ${x}0 <<'P'
import sys,glob,re
for f in glob.glob(sys.argv[1]+'/*.blood'):
    s=open(f).read(); L=s.split('\n'); out=[]
    for i,l in enumerate(L):
        if l.strip()=='' and out and (out[-1].startswith('///') or out[-1].startswith('@')): continue
        out.append(l)
    open(f,'w').write('\n'.join(out))
P
done
for x in f_s f_s0 f_c f_c0 f_p f_p0; do bld $x; done
for x in f_s f_s0; do clang probe/res_seal.o $x/lib.a -lpthread -lm -ldl -o $x/run; done; for x in f_p f_p0; do clang probe/res_pk.o $x/lib.a -lpthread -lm -ldl -o $x/run; clang $R/tj.o $x/lib.a -lpthread -lm -ldl -o $x/tj; done; for x in f_c f_c0; do clang probe/cs.o $x/lib.a -lpthread -lm -ldl -o $x/run; done
cat > fair.py <<'P'
import subprocess,collections,re
r=collections.defaultdict(list); o=lambda a:subprocess.run(a,capture_output=True,text=True).stdout
for k in range(12):
    for v in (('','0') if k%2 else ('0','')):
        for op in ('seal','open_secret','open_shared','public_of_secret','random_scalar','deal','sum','interpolate'): r['seal '+op,v].append(float(o(['f_s'+v+'/run','seal/case','seal/needles',op,'time']).split()[1]))
        r['passkey assert',v].append(float(o(['f_p'+v+'/run','passkey/case','passkey/needles','assert','time']).split()[1]))
        t=re.findall(r'(?:json|folds) ([\d.]+)',subprocess.run(['../scrub/f_p'+v+'/tj','../scrub/passkey/case'],capture_output=True,text=True,cwd='../regs').stdout); r['passkey json',v].append(float(t[0])/1e3); r['passkey folds',v].append(float(t[1]))
        r['cosign prove_holds',v].append(float(o(['f_c'+v+'/run','cs/cases/0.json','cs/cases/0.rnd','-','time'])))
for n in dict.fromkeys(k[0] for k in r): a,b=min(r[n,'0']),min(r[n,'']); print(f"{n:22} {a:8.2f} -> {b:8.2f} us  x{b/a:.3f}")
P
python3 fair.py
