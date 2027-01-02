import subprocess,re,sys,hashlib,bisect
B='/opt/rel/tools/android-ndk-4abbbcdc842f/toolchains/llvm/prebuilt/linux-x86_64/bin/'
N=sys.argv[1]; want=open('want.txt').read().split()+[l for l in open('fn.txt').read().split() if re.match(r'^blood\$std\.(os\.host_cpu|rt\.(set_)?host_cpu_word)\$',l)]
want=sorted(set(want)); syms=[]
for l in open('nm.txt'):
    f=l.split()
    if len(f)==4: syms.append((int(f[0],16),int(f[1],16),f[2],f[3]))
data=open(N,'rb').read()
secs=[]
for l in subprocess.check_output([B+'llvm-readelf','-SW',N],text=True).splitlines():
    m=re.match(r'\s*\[\s*\d+\]\s+(\S+)\s+(\S+)\s+([0-9a-f]+)\s+([0-9a-f]+)\s+([0-9a-f]+)',l)
    if m and int(m[3],16): secs.append((m[1],m[2],int(m[3],16),int(m[4],16),int(m[5],16)))
out=open('crypto-android-x64.s','w'); refs=set(); n=0
for i in range(0,len(want),600):
    t=subprocess.run([B+'llvm-objdump','-d','--no-show-raw-insn','--no-leading-addr','--disassemble-symbols='+','.join(want[i:i+600]),N],capture_output=True,text=True,check=True)
    if t.stderr: print(t.stderr[:300])
    body=re.sub(r'^.*file format.*\n','',t.stdout,flags=re.M); body=re.sub(r'\n{3,}','\n\n',body); out.write(body); n+=len(re.findall(r'^<.*>:$|^[0-9a-f]+ <.*>:$',body,re.M))
    refs|={int(x,16) for x in re.findall(r'# 0x([0-9a-f]+)',body)}
out.close(); print('functions in',n,'of',len(want))
open('sizes.tsv','w').write(''.join(f"{a:x}\t{s}\t{n}\n" for a,s,t,n in sorted(syms) if n in set(want)))
obj=sorted((a,s,t,n) for a,s,t,n in syms if t not in 'tT'); starts=[o[0] for o in obj]
named={}; loose={}
for r in sorted(refs):
    sec=next((s for s in secs if s[2]<=r<s[2]+s[4]),None)
    if sec is None or sec[0]=='.text': continue
    k=bisect.bisect_right(starts,r)-1
    if k>=0 and obj[k][0]<=r<obj[k][0]+max(obj[k][1],1): named[obj[k]]=sec
    else: loose[r]=sec
with open('data.tsv','w') as f:
    f.write('# address, section, size, sha256 of its bytes (- where the file holds none), name; then what is pointed at and has no symbol: 64 bytes from there\n')
    for (a,s,t,nm),sec in sorted(named.items()):
        h='-' if sec[1]=='NOBITS' or s==0 else hashlib.sha256(data[sec[3]+a-sec[2]:][:s]).hexdigest()
        f.write(f"{a:x}\t{sec[0]}\t{s}\t{h}\t{nm}\n")
    for r,sec in sorted(loose.items()): f.write(f"{r:x}\t{sec[0]}\t\t{'-' if sec[1]=='NOBITS' else data[sec[3]+r-sec[2]:][:64].hex()}\t\n")
print(len(named),'named',len(loose),'without a name',{s[0] for s in loose.values()})
