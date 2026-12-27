import sys,re
from drv import *
def rows(a,t,f=E+'/log/w.tsv'):
    a.c('frames',f); return [l.rstrip('\n').split('\t') for l in open(f) if re.search(t,l.split('\t')[3])]
def wait(a,t,s=30):
    end=time.time()+s
    while time.time()<end:
        r=rows(a,t)
        if r: return r
        time.sleep(.3)
    return []
def go(v,site,letter,tag=None):
    src=v; v=tag or v; a=blood('site-'+v,src,size=(900,1000)); unlock(a)
    if not a.has('=Settings'): a.until('=Settings',40)
    if a.has('=Got it'): a.press('=Got it')
    if letter: n=wait(a,rf'^{letter}, \d+$'); print(v,'letter',n and n[0][3]); a.press('='+n[0][3],1)
    else: a.click('Search~0~TextField'); a.type('harbour',1)
    good=0
    for i in range(10):
        s=[r for r in wait(a,rf'^{re.escape(site)}, \d+ accounts') if float(r[5])<940]
        if not s: print('no row for the site'); rows(a,'.',E+f'/log/letter-{v}.tsv'); break
        r=a.press('='+s[0][3],1.2); n=[x[3] for x in rows(a,'person' if v=='many' else r'^harbour.*ada') if 'Button' in x[1]]
        ok=a.pr.poll() is None and a.has('=Back') and len(n)>=2; good+=ok; print(v,i,s[0][3],r,ok,n)
        if i==9:
            for W in (900,460):
                a.c('size',W,652); time.sleep(.6)
                for look in ('dark','light'):
                    a.c('look',look); a.c('hover','3,640'); time.sleep(.8); print(a.c('shot',f'{E}/pics/site-{v}-{W}-{look}.png'))
                    a.c('frames',f'{E}/pics/site-{v}-{W}-{look}.tsv')
        a.press('=Back',.8)
    print(v,'good',good,'of 10, alive',a.pr.poll() is None); a.quit()

if sys.argv[1]=='old':
    import drv; drv.BIN=E+'/old-dk/Vulti Blood Pull.app/Contents/MacOS/vulti-blood'; go('many','quartzshop.example','Q','old')
else: go('many','harbour.example','H','ref')
