from drv import *
import glob,sys
for f in glob.glob(E+'/log/g/*'): os.remove(f)
for run in range(3):
    a=blood('gal','none',size=(900,900))
    if a.has('=Got it'): a.press('=Got it')
    a.press('=Add vault',1.3); a.press('This computer, a picture key',1.3)
    a.click('Vault name~0~TextField',.5); a.type('made up nine'); a.click('Vault name again~0~TextField',.5); a.type('made up nine'); a.press('Create vault',2); a.until('Passphrase',20)
    a.click('Passphrase~0~TextField',.5); a.type('test phrase nine lamps'); a.click('Repeat passphrase~0~TextField',.5); a.type('test phrase nine lamps'); a.press('Make code',2); print('code page',a.until('=Next',40)); time.sleep(3)
    t=time.time(); a.c('press','=Next'); n=0; pid=str(a.pr.pid)
    while time.time()-t<12:
        s=time.time()-t; r=subprocess.run([E+'/../e69/still',pid,f'{E}/log/g/{run}-{s:05.2f}.png'],capture_output=True,text=True,timeout=8)
        if r.returncode: print(r.stdout[:100]); break
        time.sleep(.1)
    print('run',run,'gallery page there:',a.has('picture 3'),len(glob.glob(f'{E}/log/g/{run}-*')),'pictures', a.c('frames',E+'/log/gal.tsv')); a.quit()
