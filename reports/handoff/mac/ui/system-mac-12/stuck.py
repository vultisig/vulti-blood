from disk import *
import sys,re
from full2 import HOME,page,edit
HOST='amber.example'; REV='Test-violet!harbour88 lamp'[::-1]
WALL=('ada','Retired','retired','Restore','Retire','Could not','Saving','Error','not written')
def seen(a): return [x for x in words(a) if x not in HOME]
def held(a): return [l.strip() for l in open(f'{E}/log/{a.name}.out',errors='replace') if 'held' in l or 'let go' in l or 'slow ' in l]
def start(name):
    a=begin(name); a.name=name; openrow(a,HOST); time.sleep(5); return a,sums(a.dir),words(a)
def reopen(a,s0,how):
    """The same program unlocks again: is the edit there; then a second program reads the folder."""
    print('  files changed since before the edit:',diff(s0,sums(a.dir))['changed'],'alive',a.pr.poll() is None)
    unlock(a); a.until('=Settings',60); time.sleep(1)
    if a.has('=Got it'): a.press('=Got it')
    return there(a,how)
def there(a,how):
    r=[x for x in words(a) if x.startswith(HOST)]
    if how=='retire': ok=a.has('=Settings') and not r; print('  unlocked:',a.has('=Settings'),'; rows of the entry in the list:',len(r),'(0: it is retired)'); 
    else:
        if r: openrow(a,HOST)
        p=page(a); ok='ada-edited' in ' '.join(p+r); print('  unlocked; row',r,'page',p)
    print('  THE EDIT IS',('THERE' if ok else 'LOST'),flush=True); return ok
def second(a):
    r=subprocess.run([E+'/vulti-vb-look','walk',a.dir,E+'/check.txt'],capture_output=True,text=True,cwd=E+'/cwd'); print('  read by a second program:',[l.split('state')[1].strip() for l in r.stdout.splitlines() if 'state ' in l],[l for l in r.stdout.splitlines() if l.lower().startswith('fail')],flush=True)
def do(a,how):
    if how=='retire': a.press('=Retire',.35)
    else: a.press('=Save',.35)
def lock_watch(a,w0,shot):
    """Lock pressed; what is new on the window until the locked home is there."""
    t=time.time(); print('  Lock:',a.c('press','=Lock')); new=[]; pic=False
    while time.time()-t<40:
        w=words(a)
        if 'Unlock' in w and 'Lock' not in w: break
        for x in w:
            if x not in w0 and x not in new: new.append(x)
        if not pic and time.time()-t>1: a.c('shot',f'{E}/pics/{shot}-waiting.png'); pic=True
        time.sleep(.1)
    print('  locked after',round(time.time()-t,2),'s; new words while it waited:',new or 'none'); a.c('shot',f'{E}/pics/{shot}-home.png'); print('  the locked home says beside its usual words:',seen(a) or 'nothing')
def lock(only,n,how='retire',secs=9):
    tag=f"lk-{only.replace('/','')}-{n}"; print(f'== {tag}: Retire, the rename to {only} held {secs} s, Lock 0.4 s after',flush=True); a,s0,w0=start(tag)
    a.c('slow',secs,only); do(a,how); w1=words(a); print('  before Lock, new words:',[x for x in w1 if x not in w0] or 'none'); lock_watch(a,w0,tag)
    time.sleep(secs+3); print('  ',held(a)[-2:],'; the home after the disk answered:',seen(a) or 'nothing new'); ok=reopen(a,s0,how); a.quit(); second(a); return ok
def idle(only,n,how,secs=60):
    tag=f"id-{only.replace('/','')}-{n}"; print(f'== {tag}: {how}, the rename to {only} held {secs} s, then idle',flush=True); a,s0,w0=start(tag)
    if how=='edit': edit(a); w0=words(a)
    a.c('slow',secs,only); do(a,how); time.sleep(1); print('  the save is out, new words:',[x for x in words(a) if x not in w0] or 'none'); a.c('shot',f'{E}/pics/{tag}-out.png'); print('  ',a.c('idle',901)); t=time.time(); home=None
    while time.time()-t<secs-3:
        if a.has('=Unlock'): home=round(time.time()-t,1); break
        time.sleep(.2)
    h=held(a); print('  locked',home,'s after the told idle; the save still held:',not any('let go' in x for x in h)); print('  the home says:',seen(a) or 'nothing new'); a.c('shot',f'{E}/pics/{tag}-home.png'); a.c('idle',0)
    while not any('let go' in x for x in held(a)) and time.time()-t<secs+30: time.sleep(1)
    if home is None: home=a.until('=Unlock',45); print('  locked only after the disk answered:',home)
    time.sleep(3); print('  after the disk answered the home says:',seen(a) or 'nothing new'); ok=reopen(a,s0,how); a.quit(); second(a); return ok
def scan(a): return a.c('scan',REV)
def base():
    print('== base: Lock with nothing held; a made-up password of the vault looked for in the program\'s own memory',flush=True); a,s0,w0=start('nv-base'); print('  open:',scan(a)); a.press('=Back',1); a.press('=Lock',2); print('  at the locked home:',a.has('=Unlock')); print('  locked, 2 s:',scan(a)); time.sleep(10); print('  locked, 12 s:',scan(a)); a.quit()
def never(only,n,stop='TERM'):
    tag=f"nv-{only.replace('/','')}-{n}"; print(f'== {tag}: Retire, the rename to {only} never comes back, Lock',flush=True); a,s0,w0=start(tag); print('  open, the made-up password in memory:',scan(a))
    a.c('slow',100000,only); do(a,'retire'); lock_watch(a,w0,tag); t=time.time()
    for s in (2,30,90):
        time.sleep(max(0,s-(time.time()-t))); print(f'  {s} s after the locked home:',scan(a),'; the home:',seen(a) or 'nothing new',flush=True)
    a.press('=Unlock',.8); drop(a,a.dir+'/picture.png'); k=a.until('Vault name',15,True); print('  Unlock in the same program: asks for the name',k)
    if k:
        time.sleep(.8); a.click('Vault name~0~TextField'); a.type('blood test one'); a.press('=Open',12); print('  12 s after Open: in the vault',a.has('=Settings'),'; says',[x for x in words(a) if x not in HOME][:12]); a.c('shot',f'{E}/pics/{tag}-again.png')
    t=time.time(); (a.pr.terminate if stop=='TERM' else a.pr.kill)()
    try: a.pr.wait(10); print('  stopped with SIG'+stop,'in',round(time.time()-t,1),'s')
    except Exception: a.pr.kill(); a.pr.wait(); print('  did not end by SIG'+stop+' within 10 s; killed')
    print('  files changed on the disk:',diff(s0,sums(a.dir))); second(a)
    b=App(tag+'-next',[BIN,'window',a.dir]); b.dir=a.dir; b.c('look','light'); b.c('at',60,60); b.c('size',900,1000); time.sleep(.6); print('  next start, the home says:',seen(b) or 'nothing new'); unlock(b); b.until('=Settings',60); time.sleep(1); 
    if b.has('=Got it'): b.press('=Got it')
    ok=there(b,'retire'); b.quit(); return ok
R=[]
if __name__=='__main__':
    for j in sys.argv[1:]:
        try: R.append((j,eval(j)))
        except SystemExit as e: R.append((j,'ENDED '+str(e))); print('  ENDED',e)
    print('SUM',R)
