import sys,re
from drv import *
import drv
which=sys.argv[1]; NAME={'new':'look-dk/Vulti Blood Site.app','old':'old-dk/Vulti Blood Pull.app'}[which]
drv.BIN=f'{E}/{NAME}/Contents/MacOS/vulti-blood'; out={}
if which=='old':
    while subprocess.run(['pgrep','-f',E+'/look-dk/'],capture_output=True).returncode==0: time.sleep(1)
def w(a):
    a.c('frames',E+f'/log/ww-{which}.tsv'); r=[]
    for l in open(E+f'/log/ww-{which}.tsv'):
        c=l.rstrip('\n').split('\t')
        if c[0]!='depth' and c[3]: r.append(c[1]+' '+c[3])
    return r
def full(a,at='450,400'):
    r=[]; 
    for _ in range(4): a.c('wheel',at,3000); time.sleep(.1)
    time.sleep(.5); last=None
    for i in range(30):
        x=w(a); r+= [y for y in x if y not in r]
        if x==last: break
        last=x; a.c('wheel',at,-300); time.sleep(.35)
    return r
def helps(a,where,topics):
    for h in topics:
        for _ in range(4): a.c('wheel','450,400',3000); time.sleep(.1)
        for _ in range(25):
            if a.has('='+h): break
            a.c('wheel','450,400',-150); time.sleep(.3)
        b=w(a); r=a.press('='+h,1.5); c=w(a); a.c('shot',f"{E}/pics/help-{which}-{h[6:].replace(' ','-').replace(',','')}.png"); out[f'{where} > {h}']=c if c!=b else ['(nothing opened: '+r+')']; a.key(53,w=1.2)
a=blood('words-'+which,'ref',size=(900,900)); time.sleep(1)
if a.has('=Got it'): out['first start sheet']=w(a); a.press('=Got it')
out['locked home']=w(a); helps(a,'locked home',['Help: While locked','Help: Unlocking']); unlock(a); a.until('=Settings',60); time.sleep(1.5)
if a.has('=Got it'): out['after unlock sheet']=w(a); a.press('=Got it')
out['list']=full(a); helps(a,'list',['Help: Your vault'])
a.press('=Settings',2.0); a.c('shot',f'{E}/pics/settings-{which}.png'); out['Settings']=full(a); helps(a,'Settings',['Help: Vulti in Chrome, Edge, Brave, Arc and Firefox','Help: Replacing a device']); a.quit()
with open(f'{E}/log/words-{which}.txt','w') as f:
    for k,v in out.items(): f.write('== '+k+'\n'+''.join('  '+x+'\n' for x in v))
print(which,{k:len(v) for k,v in out.items()})
