import os,subprocess,time,shutil,signal
E='SCRATCH/e103'
class App:
    """One of my own programs with parkit.dylib in it, worked through its pipe."""
    def __init__(s,name,argv,env=None,look='light',size=(900,652)):
        s.p=f'{E}/p.{name}'; s.o=s.p+'.out'
        for f in (s.p,s.o):
            if os.path.exists(f): os.remove(f)
        # one of my Blood copies at a time: a second one only calls the first to the front
        if '-dk/' in argv[0]:
            for _ in range(2400):
                if subprocess.run(['pgrep','-f',E+'/(look|fw|new)-dk/.*vulti-blood'],capture_output=True).returncode: break
                time.sleep(.5)
        os.mkfifo(s.p)
        e=dict(os.environ,DYLD_INSERT_LIBRARIES=E+('/parkit2.dylib' if os.environ.get('X') else '/parkit.dylib'),PARKIT=s.p,BLOOD_UI_TEST_PASTEBOARD='org.vulti.blood.stuck.test',**(env or {}))
        for k in ('VULTI_NET','VULTI_WORDS'): e.pop(k,None)
        s.log=open(f'{E}/log/{name}.out','w'); s.pr=subprocess.Popen(argv,env=e,stdin=subprocess.DEVNULL,stdout=s.log,stderr=s.log,cwd=E+'/cwd')
        for _ in range(100):
            if os.path.exists(s.o): break
            time.sleep(.1)
        s.f=open(s.o); s.look=look; s.verbose=False; time.sleep(2.0)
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
        r='\n'.join(out); r=r[len(line)+2:] if r.startswith(line+': ') else r
        if s.verbose: print(line.replace('\t',' '),'->',r[:200])
        return r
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
    def quit(s):
        try: s.pr.terminate(); s.pr.wait(5)
        except Exception: s.pr.kill()
def fresh(src,name):
    d=f'{E}/r-{name}'
    if os.path.exists(d): shutil.rmtree(d)
    shutil.copytree(f'{E}/v-{src}',d); return d
BIN=E+'/look-dk/Vulti Blood Stuck.app/Contents/MacOS/vulti-blood'
def blood(name,vault,look='light',size=(900,652)):
    d=fresh(vault,name); a=App(name,[BIN,'window',d],look=look); a.dir=d
    a.c('look',look); a.c('at',60,60); a.c('size',*size); time.sleep(.6); return a
def drop(a,file):
    shutil.copy(file,a.dir+'/drop.new'); os.rename(a.dir+'/drop.new',a.dir+'/drop.png')
def unlock(a):
    if a.has('=Got it'): a.press('=Got it')
    a.press('=Unlock',.8); drop(a,a.dir+'/picture.png'); a.until('Vault name',15,True); time.sleep(.8)
    a.click('Vault name~0~TextField'); a.type('blood test one'); a.press('=Open',.3); a.until('=Settings',10); time.sleep(1.6)
    if a.has('=Got it'): a.press('=Got it')
