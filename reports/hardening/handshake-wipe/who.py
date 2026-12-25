# gdb -batch -x who.py: which code last wrote each copy. Never prints a value.
import gdb, re, os
T=os.environ['T']; B=os.environ['B']; spots=[l.split('|') for l in os.environ['SPOTS'].split('\n') if l]
for c in ['pagination off','print frame-arguments none','confirm off','debuginfod enabled off','disable-randomization on','environment STACK_SHOW 1']: gdb.execute('set '+c)
gdb.execute('file '+B)
CLEAR=[l for l in gdb.execute('info functions stack_pairing::clear',to_string=True).split('\n') if 'clear' in l and 'matching' not in l][0]
CLEAR='stack_pairing::clear'
def loc(f):
    s=f.find_sal()
    if not s.symtab: return '?'
    p=s.symtab.filename
    for k in ('/registry/src/','/w/','/library/'):
        if k in p: p=p.split(k)[-1]
    return p[-70:]+':'+str(s.line)
def run(batch):
    gdb.execute('delete'); m=gdb.Breakpoint(CLEAR)
    gdb.execute('run --exact %s --nocapture --test-threads 1 > /dev/null 2>&1'%T,to_string=True)
    m.delete(); gdb.execute('finish',to_string=True)
    gdb.execute('set language c'); w={}
    for name,at,deep in batch:
        a=(int(at,16)+7)&~7
        w[a]=(name,deep,gdb.Breakpoint('*(unsigned long*)%d'%a,gdb.BP_WATCHPOINT,gdb.WP_WRITE),[None])
        w[a][2].silent=True
    old={a:bytes(gdb.selected_inferior().read_memory(a,8)) for a in w}
    stop=gdb.Breakpoint('look',internal=True) if False else None
    n=0
    while n<20000:
        try: gdb.execute('continue',to_string=True)
        except gdb.error: break
        if not gdb.selected_inferior().pid: break
        n+=1
        fr=gdb.newest_frame(); st=[]; f=fr
        while f is not None and len(st)<9:
            st.append((re.sub(r'<.*?>','',f.name() or '?')[-70:],loc(f))); f=f.older()
        if any(x[0].endswith('::count') or 'SPOTS' in x[0] for x in st): break
        for a in w:
            now=bytes(gdb.selected_inferior().read_memory(a,8))
            if now!=old[a]: old[a]=now; w[a][3][0]=st
    for a,(name,deep,b,s) in w.items():
        print('COPY',name.strip(),'deep',deep)
        for x in (s[0] or []): print('    %s  @%s'%x)
    try: gdb.execute('kill',to_string=True)
    except gdb.error: pass
for i in range(0,len(spots),4): run(spots[i:i+4])
