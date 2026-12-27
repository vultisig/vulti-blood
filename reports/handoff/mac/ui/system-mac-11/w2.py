import sys; from drv import *; import drv
o={}
for which,NAME in (('new','look-dk/Vulti Blood Site.app'),('old','old-dk/Vulti Blood Pull.app')):
    drv.BIN=f'{E}/{NAME}/Contents/MacOS/vulti-blood'; f=f'{E}/log/w2-{which}.tsv'; r=[]
    def w(a): a.c('frames',f); return [l.split('\t')[3] for l in open(f).read().split('\n')[1:] if l.count('\t')>6 and l.split('\t')[3]]
    if which=='old':
        while subprocess.run(['pgrep','-f',E+'/look-dk/'],capture_output=True).returncode==0: time.sleep(.5)
    a=blood('w2-'+which,'ref',size=(900,900)); a.press('=Got it',1.5) if a.has('=Got it') else None
    a.press('=Unlock',.8); drop(a,a.dir+'/picture.png'); a.until('Vault name',15,True); time.sleep(.8); a.click('Vault name~0~TextField'); a.type('blood test one'); a.press('=Open',5); r.append(('after the first unlock',w(a)))
    if a.has('=Got it'): a.press('=Got it',1.2)
    a.press('=Settings',2)
    for _ in range(30):
        ok=False; a.c('frames',f)
        for l in open(f):
            c=l.split('\t')
            if c[3]=='Help: Replacing a device' and 200<float(c[5])<680: ok=True
        if ok: break
        a.c('wheel','450,400',-90); time.sleep(.35)
    a.press('=Help: Replacing a device',1.5); r.append(('Replacing a device',w(a))); a.quit(); o[which]=r
for k in o['new']: print(k)
print('old the same:',o['old']==o['new'])
