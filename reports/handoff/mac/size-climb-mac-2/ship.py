# ship.py : starts a bundle of mine with no argument and works its window through shipkit.dylib (events posted to its own window)
import os, subprocess, time, sys
E='SCRATCH/mac3/e104'
class App:
    def __init__(s, which, log):
        s.f=f'{E}/{log}.pipe'
        for p in (s.f, s.f+'.out'):
            if os.path.exists(p): os.remove(p)
        os.mkfifo(s.f); exe=f'{E}/run{which}/Vulti Blood Ship.app/Contents/MacOS/vulti-blood'
        s.t=time.time(); s.p=subprocess.Popen([exe],env={**os.environ,'DYLD_INSERT_LIBRARIES':f'{E}/shipkit.dylib','PARKIT':s.f,'BLOOD_UI_TEST_PASTEBOARD':'org.vulti.blood.ship.test'},stdout=open(f'{E}/{log}.log','w'),stderr=subprocess.STDOUT)
        s.w=open(s.f,'w',buffering=1); s.n=0
    def c(s,*a,wait=20):
        s.w.write('\t'.join(a)+'\n'); t=time.time()
        while time.time()-t<wait:
            l=open(s.f+'.out').read().split('\n')[:-1]
            if len(l)>s.n: r=l[s.n]; s.n=len(l); return r
            if s.p.poll() is not None: return f'ENDED {s.p.returncode}'
            time.sleep(.02)
        return 'NO ANSWER'
    def tab(s): s.n=len(open(s.f+'.out').read().split('\n'))-1
    def words(s):
        f=s.f+'.tsv'; s.c('frames',f); return [(l.split('\t')[1][2:],l.split('\t')[3]) for l in open(f).read().split('\n')[1:] if l and l.split('\t')[3]]
    def end(s):
        s.w.write('quit\n'); time.sleep(.4); s.w.close()
        try: return s.p.wait(10)
        except subprocess.TimeoutExpired: s.p.terminate(); return 'ended by pid'
