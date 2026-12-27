import sys,shutil,hashlib
from drv import *
import drv
MNT=E+'/mnt'
def free():
    s=os.statvfs(MNT); return s.f_bavail*s.f_frsize
def fill():
    """One file of mine grows, synced each round, until not one byte more goes in three times running."""
    dry=0; f=os.open(MNT+'/filler',os.O_WRONLY|os.O_CREAT|os.O_APPEND); err=None
    while dry<3:
        got=0
        for n in (1<<20,65536,4096,512,1):
            while True:
                try: w=os.write(f,b'\0'*n)
                except OSError as e: err=e; break
                got+=w
                if w<n: break
        try: os.fsync(f)
        except OSError as e: err=e
        dry=0 if got else dry+1; time.sleep(.2)
    os.close(f); r=[]
    for n in (1,4096,60000):
        try:
            with open(MNT+'/probe','wb',0) as p: p.write(b'x'*n); os.fsync(p.fileno()); r.append(f'{n} bytes: went in')
        except OSError as e: r.append(f'{n} bytes: {e.strerror}')
    try: os.remove(MNT+'/probe')
    except OSError: pass
    print('  filled:',err,', free by statvfs',free(),'; a new file of',r,flush=True)
def empty(): os.remove(MNT+'/filler'); print('  room again, free',free(),flush=True)
def words(a,f=None):
    f=f or E+'/log/d.tsv'; a.c('frames',f); return [l.split('\t')[3] for l in open(f) if l.split('\t')[1] in('AXStaticText','AXButton','AXHeading','AXTextField','AXTextArea') and l.split('\t')[3]]
def sums(d):
    o={}
    for r,_,fs in os.walk(d):
        for n in fs: p=os.path.join(r,n); o[os.path.relpath(p,d)]=hashlib.sha256(open(p,'rb').read()).hexdigest()[:12]
    return o
def diff(x,y): return {'changed':[k for k in x if k in y and x[k]!=y[k]],'gone':[k for k in x if k not in y],'new':[k for k in y if k not in x]}
def begin(name):
    d=MNT+'/v'
    if os.path.exists(d): shutil.rmtree(d)
    shutil.copytree(E+'/v-ref',d); a=App(name,[BIN,'window',d]); a.dir=d; a.c('look','light'); a.c('at',60,60); a.c('size',900,1000); time.sleep(.6); unlock(a)
    if not a.has('=Settings'): a.until('=Settings',60)
    if a.has('=Got it'): a.press('=Got it')
    return a
def openrow(a,t):
    a.press(t+'~0~Button',1.3)
def lock_and_time(a,how='press'):
    t=time.time(); print('  Lock:',a.c('press','=Lock') if how=='press' else a.c('key',37,'c','l'))
    while time.time()-t<30:
        if a.has('=Unlock'): return round(time.time()-t,2)
        time.sleep(.05)
    return None
