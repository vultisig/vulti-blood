import os,subprocess,time,shutil,re
E='SCRATCH/mac3/e107'; HOME=os.environ['HOME']
DK=E+'/dk/Frame Probe 107.app/Contents/MacOS/vulti-blood'; HARD=E+'/fw/Frame Probe 107.app/Contents/MacOS/vulti-blood'
OWN=HOME+'/Library/Application Support/Frame Probe 107'; GROUP=HOME+'/Library/Group Containers/243DQ8379V.test.frameprobe107.shared'
def cut(s): return s.replace(E,'E').replace(HOME,'HOME')
def mine(): return subprocess.run(['pgrep','-f',E+'/(dk|fw)/.*vulti-blood'],capture_output=True,text=True).stdout.split()
def tree(d):
    o={}
    for r,ds,fs in os.walk(d):
        for n in ds+fs:
            p=os.path.join(r,n)
            try: s=os.lstat(p)
            except OSError: continue
            o[os.path.relpath(p,d)]=(s.st_mtime_ns,s.st_size)
    return o
def changed(a,b): return {'new':sorted(k for k in b if k not in a),'changed':sorted(k for k in a if k in b and a[k]!=b[k] and not os.path.isdir(k)),'gone':sorted(k for k in a if k not in b)}
class App:
    def __init__(s,name,args,env=None,keys='deny'):
        for _ in range(600):
            if not mine(): break
            time.sleep(.2)
        s.p=f'{E}/p.{name}'; s.o=s.p+'.out'; s.opens=f'{E}/log/{name}.opens'
        for f in (s.p,s.o,s.opens):
            if os.path.exists(f): os.remove(f)
        os.mkfifo(s.p); s.began=time.time()
        v={'DYLD_INSERT_LIBRARIES':E+'/parkit.dylib:'+E+'/opens.dylib','PARKIT':s.p,'OPENS':s.opens,'BLOOD_UI_TEST_PASTEBOARD':'test.frameprobe107.board',**(env or {})}
        e={k:x for k,x in os.environ.items() if not k.startswith('VULTI')}
        s.log=open(f'{E}/log/{name}.out','w')
        # /usr/bin/env sets the variables after sandbox-exec, which drops DYLD_*
        s.pr=subprocess.Popen([E+'/sb',keys,'/usr/bin/env',*[f'{k}={x}' for k,x in v.items()],DK,*args],env=e,stdin=subprocess.DEVNULL,stdout=s.log,stderr=s.log,cwd=E+'/cwd')
        for _ in range(100):
            if os.path.exists(s.o) or s.pr.poll() is not None: break
            time.sleep(.1)
        s.f=open(s.o) if os.path.exists(s.o) else None; time.sleep(2.0)
    def raw(s,line,wait=20):
        with open(s.p,'w') as f: f.write(line+'\nsay\t#\n')
        out=[]; end=time.time()+wait; buf=''
        while time.time()<end:
            l=s.f.readline()
            if not l:
                if s.pr.poll() is not None: raise SystemExit('program ended: '+line)
                time.sleep(.01); continue
            buf+=l
            if not buf.endswith('\n'): continue
            if buf=='== #\n': break
            out.append(buf.rstrip('\n')); buf=''
        r='\n'.join(out); return r[len(line)+2:] if r.startswith(line+': ') else r
    def c(s,*a): return s.raw('\t'.join(str(x) for x in a))
    def has(s,t): return s.c('has',t).startswith('yes')
    def until(s,t,sec=8,poke=False):
        end=time.time()+sec; i=0
        while time.time()<end:
            if s.has(t): return True
            if poke: i+=1; s.c('hover',f'{700+i%50},600')
            time.sleep(.15)
        print('   NOT THERE',t); return False
    def press(s,t,w=1.1):
        for _ in range(8):
            r=s.c('press',t)
            if r!='NOT FOUND': break
            time.sleep(.25)
        if not (r.startswith('pressed') or r.startswith('still')): print('   press',t,'->',r)
        time.sleep(w); return r
    def click(s,t,w=.4):
        r=s.c('click',t)
        if r=='NOT FOUND': print('   click',t,'->',r)
        time.sleep(w); return r
    def type(s,t,w=.4): s.c('type',t); time.sleep(w)
    def key(s,*a,w=.4): s.c('key',*a); time.sleep(w)
    def words(s):
        f=E+'/log/w.tsv'; s.c('frames',f); return [l.split('\t')[3] for l in open(f) if l.split('\t')[1] in ('AXStaticText','AXButton','AXHeading','AXTextField','AXTextArea') and l.split('\t')[3]]
    def files(s):
        m=subprocess.run(['lsof','-nP','-Fn','-p',str(s.pr.pid)],capture_output=True,text=True).stdout
        return sorted({cut(l[1:]) for l in m.splitlines() if l.startswith('n') and any(w in l for w in ('Application Support','Group Containers','/e107/r-','Shared/Frame','libvulti_blood'))})
    def opened(s):
        """What the log of opens says, by folder: (read, written, others), and the keychain."""
        o={}
        for l in open(s.opens,errors='replace') if os.path.exists(s.opens) else []:
            w,_,p=l.strip().partition(' ')
            k='keychain' if w=='keychain' else 'TEST folder' if '/e107/r-' in p else 'its OWN folder' if '/Application Support/Frame Probe 107' in p else 'its OWN group' if '.test.frameprobe107.shared' in p else 'OWNER' if 'Vulti' in p else 'elsewhere'
            o.setdefault(k,{}).setdefault(w,set()).add(cut(p) if k in('keychain','elsewhere','OWNER') else os.path.basename(p) or p)
        return o
    def quit(s):
        try: s.pr.terminate(); s.pr.wait(5)
        except Exception: s.pr.kill(); s.pr.wait()
        for f in (s.p,s.o):
            if os.path.exists(f): os.remove(f)
def drop(a,file): shutil.copy(file,a.dir+'/drop.new'); os.rename(a.dir+'/drop.new',a.dir+'/drop.png')
def unlock(a,name='blood test one'):
    if a.has('=Got it'): a.press('=Got it')
    a.press('=Unlock',.8); drop(a,a.dir+'/picture.png'); a.until('Vault name',15,True); time.sleep(.8)
    a.click('Vault name~0~TextField'); a.type(name); a.press('=Open',.3); a.until('=Settings',15); time.sleep(1.2)
    if a.has('=Got it'): a.press('=Got it')
def fresh(name,src='v-ref'):
    d=f'{E}/r-{name}'
    if os.path.exists(d): shutil.rmtree(d)
    shutil.copytree(f'{E}/{src}',d); return d
