from disk import *
HOST='amber.example'
def scene(name,how):
    print('==',name,how,flush=True); a=begin(name); s0=None
    openrow(a,HOST) if a.has(HOST+'~0~Button') else print('  no row'); time.sleep(2)
    s0=sums(a.dir); fill()
    a.press('=Edit',1.4); a.click('Username~0~TextField'); a.key(0,'c','a',w=.2); a.type('ada-edited',.6)
    w0=words(a)
    if how!='unsaved':
        a.c('press','=Save'); 
        if how=='refused': time.sleep(2.5); w=words(a); print('  after Save, new words:',[x for x in w if x not in w0],'| form still there:',a.has('=Save')); a.c('shot',f'{E}/pics/full-refused.png')
    if a.has('=OK'):
        a.press('=OK',1); w=words(a); print('  after OK: form still there:',a.has('=Save'),'typed name kept:',[x for x in w if 'ada' in x])
    if how=='refused' and a.has('=Cancel') : a.press('=Cancel',.8); print('  after Cancel, asked:',[x for x in words(a) if 'iscard' in x or 'eep' in x])
    b=a.has('=Lock'); 
    if not b: a.press('=Back',.6)
    t=lock_and_time(a); print('  the locked home after',t,'s'); time.sleep(1.5); print('  the home says:',words(a)); a.c('shot',f'{E}/pics/full-{how}-locked.png')
    print('  files while full:',diff(s0,sums(a.dir)),'alive',a.pr.poll() is None); empty(); time.sleep(1)
    unlock(a); a.until('=Settings',60); time.sleep(1); 
    if a.has('=Got it'): a.press('=Got it')
    n=[x for x in words(a) if ', ada' in x or 'harbour' in x]; openrow(a,HOST); u=[x for x in words(a) if x.startswith('ada')]; print('  after room, unlocked:',a.has('=Edit'),'username',u,'notice',[x for x in words(a) if 'sav' in x.lower()][:3])
    # and a save works again
    a.press('=Edit',1.4); a.click('Username~0~TextField'); a.key(0,'c','a',w=.2); a.type('ada-later',.6); a.press('=Save',2); print('  a save now:',[x for x in words(a) if x.startswith('ada')])
    print('  Lock again after',(a.press('=Back',.8),lock_and_time(a))[1]); a.quit()
    r=subprocess.run([E+'/vulti-vb-look','walk',a.dir,E+'/check.txt'],capture_output=True,text=True,cwd=E+'/cwd'); print('  read by a second program:',[l for l in r.stdout.splitlines() if 'state' in l or 'FAIL' in l.upper()])
import sys
for h in sys.argv[1:]: scene('full-'+h,h)
