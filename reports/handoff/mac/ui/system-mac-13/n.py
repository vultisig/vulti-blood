from drv import *
from a_show import show
ok=0
for n in range(1,6):
    for d in (OWN,):
        if os.path.isdir(d): shutil.rmtree(d)
    a=App(f'N{n}',[],None,keys='deny'); t=time.time()
    while time.time()-t<10 and not (a.has('=Add vault') or a.has('=Unlock')): time.sleep(.3)
    w=a.words(); fl=a.files(); add=a.has('=Add vault'); un=a.has('=Unlock'); time.sleep(1)
    if n==1: print('windows:',a.c('windows')); print(a.c('shotmain',E+'/pics/normal-home.png'))
    alive=a.pr.poll() is None; a.quit(); o=a.opened(); print(f'{time.strftime("%T")} N{n}: runs {alive}; "Add vault" {add}, "Unlock" {un}; words {w}'); ok+=add and not un
    for k in ('TEST folder','its OWN folder','its OWN group','keychain','OWNER','elsewhere'): print('   ',k+':',show(k,o) or 'nothing')
    print('    its own folder holds:',sorted(tree(OWN)),flush=True)
print('SUM normal start, its own empty folder:',ok,'of 5')
