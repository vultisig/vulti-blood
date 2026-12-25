import subprocess,os,statistics as st
S='/tmp/claude-0/s/624822273889/scratchpad/scrub/';ops={'e':'enroll_part','h':'enroll_part higher','f':'enroll_finish','s':'seal_part','o':'open_part','p':'prove_holds'};b=['cs','cs_mid2'];r={}
print('load',os.getloadavg())
for k in range(25):
    for o in ops:
        for v in (b if k%2 else b[::-1]):r.setdefault((o,v),[]).append(float(subprocess.run([S+v+'/run2',S+'cases2/0',o,'time'],capture_output=True,text=True,check=True).stdout))
for o,n in ops.items():
    x,y=r[o,'cs'],r[o,'cs_mid2'];print(f"{n:20} best {min(x):.1f} -> {min(y):.1f} us x{min(y)/min(x):.3f}   median {st.median(x):.1f} -> {st.median(y):.1f} us x{st.median(y)/st.median(x):.3f}")
print('load',os.getloadavg())
