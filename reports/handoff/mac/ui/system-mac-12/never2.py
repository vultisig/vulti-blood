from stuck import *
import glob
def tmp(a): return [os.path.relpath(p,a.dir) for p in glob.glob(a.dir+'/**/.*blood-tmp*',recursive=True)]
def ask(only,secs=60):
    tag='ask-'+only.replace('/',''); print(f'== {tag}: held {secs} s, Lock, Unlock pressed 5 s after',flush=True); a,s0,w0=start(tag); a.c('slow',secs,only); do(a,'retire'); t=time.time(); lock_watch(a,w0,tag); time.sleep(5)
    a.press('=Unlock',.8); drop(a,a.dir+'/picture.png'); last=None; said=False
    while time.time()-t<secs+25:
        w=words(a); go=any('let go' in x for x in held(a))
        if go and not said: print(f'  {time.time()-t:.0f} s: the disk answers'); said=True
        if w!=last: print(f'  {time.time()-t:.0f} s after Retire the window says:',w[:14],flush=True); last=w
        if not said and time.time()-t>secs/2 and not os.path.exists(f'{E}/pics/{tag}-wait.png'): a.c('shot',f'{E}/pics/{tag}-wait.png'); print('  picture; password in memory:',scan(a))
        if a.has('Vault name'): break
        time.sleep(.5)
    if a.has('Vault name'):
        time.sleep(.8); a.click('Vault name~0~TextField'); a.type('blood test one'); a.press('=Open',.3); a.until('=Settings',20); time.sleep(1); 
        if a.has('=Got it'): a.press('=Got it')
        there(a,'retire')
    a.quit()
def left():
    print('== the half-made file after a stop, and the next start',flush=True); a,s0,w0=start('left'); a.c('slow',100000,'activity.bin'); do(a,'retire'); lock_watch(a,w0,'left'); a.pr.kill(); a.pr.wait(); print('  left on the disk:',tmp(a))
    b=App('left-next',[BIN,'window',a.dir]); b.dir=a.dir; b.c('at',60,60); b.c('size',900,1000); time.sleep(1); unlock(b); b.until('=Settings',60); time.sleep(3); print('  after the next unlock:',tmp(b)); openrow(b,'reuse.example'); b.press('=Retire',3); print('  after the next save:',tmp(b)); d=tmp(b)
    if d: raw=open(b.dir+'/'+d[0],'rb').read(); print('  its bytes:',len(raw),'; made-up names or passwords readable in it:',sum(raw.count(x) for x in (b'amber.example',b'fernmail',REV[::-1].encode())))
    b.quit()
for j in sys.argv[1:]: eval(j)
