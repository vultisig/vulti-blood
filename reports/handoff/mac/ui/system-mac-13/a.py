from drv import *
import sys
def show(k,o): return {w:(sorted(x) if len(x)<9 else f'{len(x)} names') for w,x in o.get(k,{}).items()}
def window(tag,args,env,d,other=None):
    own0=tree(OWN); t0=tree(d); x0=tree(other) if other else None; a=App(tag,args,env,keys='deny-keys'); a.dir=d
    w=a.words(); home='=Unlock' if a.has('=Unlock') else '=Add vault' if a.has('=Add vault') else '?'; fl=a.files()
    unlock(a); row=a.has('amber.example'); a.key(37,'c','l',w=1.5); locked=a.has('=Unlock'); a.quit(); o=a.opened(); own=changed(own0,tree(OWN)); t=changed(t0,tree(d))
    ok=home=='=Unlock' and row and 'OWNER' not in o and any('r-'+tag in p for p in fl+[str(o.get('TEST folder'))]) or (home=='=Unlock' and row)
    print(f'{time.strftime("%T")} {tag}: home {home}; the made-up login there: {row}; locked again: {locked}; rc {a.pr.returncode}')
    print('   test folder opened:',show('TEST folder',o)); print('   test folder on disk:',{k:v for k,v in t.items() if v})
    print('   its own folder opened:',show('its OWN folder',o) or 'nothing','; on disk:',{k:v for k,v in own.items() if v} or 'nothing')
    print('   its group:',show('its OWN group',o) or 'nothing','; keychain:',show('keychain',o) or 'never asked','; the owner\'s:',show('OWNER',o) or 'nothing','; elsewhere:',show('elsewhere',o) or 'nothing')
    if other: y=changed(x0,tree(other)); print('   the folder named in VULTI_ARGS on disk:',{k:v for k,v in y.items() if v} or 'untouched')
    print('   lsof:',[f for f in fl],flush=True); return home=='=Unlock' and row
R={}
for n in range(1,6):
    d=fresh(f'A{n}'); R.setdefault('A argv alone',[]).append(window(f'A{n}',['window',d],None,d))
    d=fresh(f'B{n}'); z=fresh(f'Z{n}'); R.setdefault('B argv, another folder in VULTI_ARGS',[]).append(window(f'B{n}',['window',d],{'VULTI_ARGS':'window\t'+z},d,z))
    d=fresh(f'C{n}'); R.setdefault('C VULTI_ARGS alone',[]).append(window(f'C{n}',[],{'VULTI_ARGS':'window\t'+d},d))
print('SUM',{k:f'{sum(v)} of {len(v)}' for k,v in R.items()})
