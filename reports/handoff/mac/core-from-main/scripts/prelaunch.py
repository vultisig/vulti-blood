"""prelaunch.py APP: the check before a first launch (decision 31), on the bundle as it lies on disk; launches nothing.
Every Mach-O file: names of the real app in its bytes (UTF-8 and UTF-16), and in short Swift texts put together in the machine code
(up to 15 bytes, two registers); every other file: the same bytes. Prints counts; exit 1 on any hit."""
import subprocess,sys,re,os,struct,collections
NAMES=[rb"org\.vulti\.app",rb"org\.vulti\.mac",rb"org\.vulti\.shared",rb"org\.vulti\.otpauth",rb"org\.vulti\.mcp",rb"org\.vulti\.native-host",rb"org\.vulti\.safari",rb"org\.vulti\.autofill",
 rb"com\.vulti\.host",rb"5BP27CHH4Y",rb"_vulti\._tcp",rb"/Users/Shared/Vulti(?! Blood)",rb"Application Support/Vulti(?! Blood)",rb"NativeMessagingHosts",rb"SMAppService"]
wide=lambda p: b"".join(re.escape(bytes([c]))+b"\0" for c in re.sub(rb"\(\?.*?\)|\\",b"",p))
PAT=[(n.decode(),re.compile(n),re.compile(wide(n))) for n in NAMES]
def inline(f):
    """short texts: a register filled by mov/movk with 8 letters, then another with the rest and Swift's length byte"""
    out=subprocess.run(["otool","-arch","arm64","-tv",f],capture_output=True,text=True).stdout
    regs={};last=collections.deque(maxlen=12);got=collections.Counter();ports=collections.Counter()
    for l in out.splitlines():
        m=re.match(r"[0-9a-f]+\s+(mov|movk|movz)\s+([wx])(\d+), #(-?0x[0-9a-f]+|-?\d+)(?:, lsl #(\d+))?",l)
        if not m: continue
        op,_,n,v,s=m.groups(); v=int(v,0)&(2**64-1); s=int(s or 0)
        if v in(47823,47833,47824): ports[v]+=1
        regs[n]=(regs.get(n,0)&~(0xffff<<s)|(v<<s))&(2**64-1) if op=="movk" else (v<<s)&(2**64-1)
        b=struct.pack("<Q",regs[n]); last.append(b)
        if s!=48 and op=="movk": continue
        k=b[7]&0xf
        if b[7]&0xe0==0xe0:                                  # a small string's second half: count in the low 4 bits
            for a in list(last)[:-1]:
                if k>8 and all(32<=c<127 for c in a) and all(32<=c<127 for c in b[:k-8]): got[(a+b[:k-8]).decode()]+=1
    return got,ports
app=sys.argv[1]; hits=machos=others=0
for d,_,fs in os.walk(app):
    for f in sorted(fs):
        p=os.path.join(d,f); data=open(p,"rb").read(); macho=data[:4] in(b"\xcf\xfa\xed\xfe",b"\xca\xfe\xba\xbe"); rel=os.path.relpath(p,app)
        machos+=macho; others+=not macho
        h={n:len(a.findall(data))+len(w.findall(data)) for n,a,w in PAT}; h={n:c for n,c in h.items() if c}
        if macho:
            got,ports=inline(p); short={t:c for t,c in got.items() if re.search(r"org\.vulti\.(app|mac|mcp)$|^_vulti\._tcp$|^com\.vulti\.host",t)}
            own={t:c for t,c in got.items() if "vulti" in t.lower() and t not in short}
            print(f"Mach-O {rel}: names in bytes {h or 0}, short texts in code {short or 0}; own short texts {own or 0}; ports {dict(ports)}"); hits+=sum(short.values())
        elif h: print(f"file {rel}: {h}")
        hits+=sum(h.values())
print(f"{machos} Mach-O files, {others} other files, {hits} hits"); sys.exit(hits>0)
