# after Lock: copies of a made-up short password and note (18 bytes each) in the copy's own memory. While the note or the shown password is on the window nothing of mine reads the
# window (clicks go to fixed points), or my own reading would leave copies.
import drv,sys
from drv import *
tag,bin_,procs,cycles=sys.argv[1],sys.argv[2],int(sys.argv[3]),int(sys.argv[4])
if bin_!='-': drv.DK=bin_; drv.mine=lambda: []
P1,N1='Tin-kettle 47 moss'[::-1],'wren by the gate 9'[::-1]
def scan(): return [int(a.c('scan',x).split()[0]) for x in (P1,N1)]
def at(x,y,w): a.c('click',f'{x},{y}'); time.sleep(w)
bad=[]; n=0; opened=[]; ended=0
for p in range(procs):
    d=fresh(f'{tag}{p}'); a=App(f'{tag}{p}',['window',d],None,keys='deny-keys'); a.dir=d
    try:
        a.c('look','light'); a.c('size',900,900); time.sleep(.6)
        for c in range(cycles):
            unlock(a); kind=('look','cancel','save')[c%3]; a.press('amber.example~0~Button',1.2); at(756,145,.5)
            if kind!='look': at(864,42,1.0); at(605,320,.4); at(*((558,742) if kind=='cancel' else (632,742)),1.2)
            o=scan(); opened.append(o); at(114,42,1.0)
            if not a.has('=Lock'): print('   not on the list',a.words()[:6]); at(114,42,1.0)
            a.press('=Lock',2.0); home=a.has('=Unlock'); s=scan(); n+=home
            if not home: print('   not locked'); continue
            if any(s): time.sleep(10); s2=scan(); bad.append((p,c,kind,s,s2)); print(f'{time.strftime("%T")} {tag} process {p} lock {c} ({kind}): open {o}, 2 s after Lock {s}, 12 s after {s2}',flush=True)
    except SystemExit as e: ended+=1; print('   ENDED',e,flush=True)
    a.quit(); print(f'{time.strftime("%T")} {tag} process {p} done, {n} locks, {len(bad)} with a copy left',flush=True)
print(f'SUM {tag}: {n} locks in {procs} processes; with a password left {sum(1 for b in bad if b[3][0])}, with a note left {sum(1 for b in bad if b[3][1])}; still there 12 s after {sum(1 for b in bad if any(b[4]))}; programs that ended {ended}; while open: password {min(o[0] for o in opened)} to {max(o[0] for o in opened)}, note {min(o[1] for o in opened)} to {max(o[1] for o in opened)}; by kind',{k:sum(1 for b in bad if b[2]==k) for k in ('look','cancel','save')})
