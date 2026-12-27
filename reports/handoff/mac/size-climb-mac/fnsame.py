"""fnsame.py <map A> <program A> <map B> <program B> [regex]: machine code of each function of both programs, addresses masked: how many are the same.
A name is compared without the hash after its last $ when that differs; several bodies of one name are compared as a set."""
import re,sys,struct,collections,hashlib
R=re.compile(sys.argv[5] if len(sys.argv)>5 else '.')
def load(m,exe):
    d=open(exe,'rb').read(); base=0x100000000; out=collections.defaultdict(list); on=False; secs=[]; ins=False
    for l in open(m,errors='replace'):
        if l.startswith('# Sections'): ins=True; continue
        if l.startswith('# Symbols'): on=True; ins=False; continue
        if l.startswith('# Dead'): break
        if ins:
            x=re.match(r'0x(\w+)\s+0x(\w+)\s+(\S+)\s+(\S+)',l)
            if x and x[4]=='__text': lo=int(x[1],16); hi=lo+int(x[2],16)
        p=l.rstrip('\n').split('\t')
        if on and len(p)==3 and p[0].startswith('0x'):
            a=int(p[0],16); s=int(p[1],16); n=p[2].split('] ',1)[-1]
            if not(lo<=a<hi) or not R.search(n): continue
            w=struct.unpack('<%dI'%(s//4),d[a-base:a-base+s//4*4]); o=[]
            pages={}
            for i in w:
                if (i&0x7c000000)==0x14000000: i&=0xfc000000          # b, bl
                elif (i&0x9f000000) in(0x90000000,0x10000000): i&=0x9f00001f  # adrp, adr
                elif (i&0xff000000)in(0x91000000,): i&=0xffc003ff       # add x, #lo12
                elif (i&0x3b000000)==0x39000000: i&=0xffc003ff          # ldr/str unsigned offset
                o.append(i)
            while o and o[-1] in(0xd503201f,0): o.pop()
            n=re.sub(r'\$[0-9a-f]{32}$','',n); n=re.sub(r'priv\.\w+?\.','',n)
            out[n].append(hashlib.sha1(struct.pack('<%dI'%len(o),*o)).hexdigest())
    return out
A=load(*sys.argv[1:3]); B=load(*sys.argv[3:5])
both=[n for n in A if n in B]; same=[n for n in both if set(A[n])==set(B[n])]
print('in A',len(A),'in B',len(B),'in both',len(both),'the same',len(same),'only in A',len(A)-len(both),'only in B',len(B)-len(both))
for n in [n for n in both if set(A[n])!=set(B[n])][:15]: print('  differs',n[:120])
for n in [n for n in A if n not in B][:8]: print('  gone',n[:120])
