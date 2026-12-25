import subprocess,collections,os
S='/tmp/claude-0/s/624822273889/scratchpad/scrub/'
sets=[('seal',['seal','s_hold','s_mid','s_all'],['seal','open_secret','open_shared','public_of_secret','random_scalar','deal','sum','interpolate'],8),('passkey',['passkey','p_hold','p_mid','p_fin','p_all'],['assert'],14)]
print('load',os.getloadavg())
for n,b,ops,R in sets:
    r=collections.defaultdict(list)
    for k in range(R):
        for op in ops:
            for v in b[k%len(b):]+b[:k%len(b)]:
                o=subprocess.run([S+v+'/run',S+v+'/case',S+v+'/needles',op,'time'],capture_output=True,text=True).stdout.split()
                r[op,v].append(float(o[1]))   # fastest batch
    for op in ops:
        m=min(r[op,b[0]]);srt=lambda v:sorted(r[op,v])
        print(op,*(f"{v} {min(r[op,v]):.2f} x{min(r[op,v])/m:.3f} (2nd {srt(v)[1]:.2f}, median {srt(v)[len(srt(v))//2]:.2f})" for v in b),sep=' | ',flush=True)
print('load',os.getloadavg())
