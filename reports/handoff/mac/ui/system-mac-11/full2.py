from disk import *
import sys
HOST='amber.example'
def until_home(a,lim):
    t=time.time()
    while time.time()-t<lim:
        if a.has('=Unlock'): return round(time.time()-t,2)
        time.sleep(.05)
def page(a): return [x for x in words(a) if x.startswith(('ada','Retired','retired','Restore','Retire'))]
def after(a,s0,had):
    print('  the home says:',[x for x in words(a) if x not in HOME] or 'nothing new'); print('  files:',diff(s0,sums(a.dir)),'alive',a.pr.poll() is None)
    if had: empty(); time.sleep(1)
    unlock(a); a.until('=Settings',60); time.sleep(1)
    if a.has('=Got it'): a.press('=Got it')
    r=[x for x in words(a) if x.startswith(HOST)]; print('  unlocked again:',a.has('=Settings'),'; in the list:',r)
    if r: openrow(a,HOST); print('  the entry:',page(a))
    a.quit(); r=subprocess.run([E+'/vulti-vb-look','walk',a.dir,E+'/check.txt'],capture_output=True,text=True,cwd=E+'/cwd'); print('  read by a second program:',[l.split('state')[1].strip() for l in r.stdout.splitlines() if 'state ' in l],[l for l in r.stdout.splitlines() if l.lower().startswith('fail')],flush=True)
HOME=['software key','VULTI','Site, App or File','Get','Help: While locked','Unlock','Scan','Needs your key','Help: Unlocking','Version 26.6 (1)','Inbox']
def edit(a): a.press('=Edit',1.4); a.click('Username~0~TextField'); a.key(0,'c','a',w=.2); a.type('ada-edited',.6)
def full_retire(n):
    print('== full disk, Retire (no form), then Lock',n); a=begin(f'fr{n}'); openrow(a,HOST); time.sleep(2); s0=sums(a.dir); fill()
    a.press('=Retire',2.5); w=words(a); print('  says:',[x for x in w if x in('Error','not written','OK')]); 
    if a.has('=OK'): a.press('=OK',.8)
    print('  the page now:',page(a)); a.press('=Back',.8); print('  locked after',lock_and_time(a),'s'); time.sleep(1); after(a,s0,True)
def idle(kind):
    print('== full disk, idle:',kind); a=begin('id-'+kind); openrow(a,HOST); time.sleep(2); s0=sums(a.dir); fill(); edit(a)
    if kind=='alert-up': a.press('=Save',2.5); print('  says:',[x for x in words(a) if x in('Error','not written','OK')])
    print('  ',a.c('idle',901)); print('  the home after',until_home(a,75),'s of the told idle (it looks every 30 s)'); time.sleep(1); after(a,s0,True)
def slow(kind):
    print('== a disk that takes 9 s for one file of the save,',kind); a=begin('sl-'+kind); openrow(a,HOST); time.sleep(2); s0=sums(a.dir)
    if kind=='lock':
        a.c('slow',9); a.press('=Retire',.4); a.press('=Back',.3); print('  locked after',lock_and_time(a),'s')
    else:
        edit(a); a.c('slow',9); a.press('=Save',.3); print('  ',a.c('idle',901)); print('  the home after',until_home(a,75),'s of the told idle')
    print('  slow:',a.c('slow',9)); print('  the home says:',[x for x in words(a) if x not in HOME] or 'nothing new'); print('  files at the lock:',diff(s0,sums(a.dir))); a.c('slow',0); time.sleep(12); after(a,s0,False)
def late_change():
    print('== refused, then room, then another change without a lock between'); a=begin('lc'); openrow(a,HOST); time.sleep(2); fill(); edit(a); a.press('=Save',2.5); a.press('=OK',.8); a.press('=Cancel',1); print('  the page now:',page(a)); s0=sums(a.dir); empty(); a.press('=Back',.8); openrow(a,'reuse.example'); a.press('=Retire',2.5); print('  says:',[x for x in words(a) if x in('Error','not written','OK')],page(a)); a.press('=Back',.8); print('  locked after',lock_and_time(a),'s'); time.sleep(1); after(a,s0,False)
def order(only,back=True,wait=.4):
    print('== what is written after Retire, held:',only or 'nothing'); a=begin('or-'+only.replace('/','')+str(int(time.time())%1000)); openrow(a,HOST); time.sleep(5); s0=sums(a.dir)
    if only: a.c('slow',9,only)
    else: a.c('slow',0)
    a.press('=Retire',wait)
    print('  on the page or the list:',a.has('=Lock'))
    if only or wait<1: print('  locked after',lock_and_time(a),'s')
    time.sleep(12); print('  files:',diff(s0,sums(a.dir))); after(a,s0,False)
for j in sys.argv[1:]: exec(j)
