from stuck import *
def full(n,room_before=False):
    tag=f"fu-{n}{'r' if room_before else ''}"; print(f'== {tag}: disk full; edit, Save, OK, Cancel, '+('room again, ' if room_before else '')+'Lock',flush=True); a,s0,_=start(tag); fill(); edit(a); w0=words(a)
    a.press('=Save',2.5); print('  after Save, new words:',[x for x in words(a) if x not in w0]); a.press('=OK',1); a.press('=Cancel',1); print('  after Cancel the page:',page(a))
    if room_before: empty(); time.sleep(1)
    if not a.has('=Lock'): a.press('=Back',.6)
    t=time.time(); a.c('press','=Lock')
    while time.time()-t<30 and not (a.has('=Unlock') or a.has('Could not save the vault')): time.sleep(.05)
    print('  locked after',round(time.time()-t,2),'s'); time.sleep(1.5); s=seen(a); print('  THE HOME SAYS beside its usual words:',s or 'nothing'); a.c('shot',f'{E}/pics/{tag}-home.png'); time.sleep(8); print('  10 s later:',seen(a) or 'nothing'); print('  files changed:',diff(s0,sums(a.dir))['changed'])
    if not room_before: empty(); time.sleep(1)
    if a.has('=OK'): a.press('=OK',1); a.c('shot',f'{E}/pics/{tag}-ok.png'); print('  after OK:',seen(a) or 'the usual home')
    ok=reopen(a,s0,'edit'); a.press('=Back',.8); print('  Lock again after',lock_and_time(a),'s; the home now:',seen(a) or 'nothing'); a.quit(); second(a); return (s,ok)
if __name__=='__main__':
    for j in sys.argv[1:]: R.append((j,eval(j)))
    print('SUM',R)
