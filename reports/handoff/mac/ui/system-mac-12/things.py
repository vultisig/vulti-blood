from stuck import *
import json
W='DEV/Vulti/vulti/i18n/words/'
FW=E+'/fw-dk/Vulti Blood Stuck.app/Contents/MacOS/vulti-blood'
def sh(*a):
    r=subprocess.run(list(a),capture_output=True,text=True); return (r.stdout+r.stderr).replace(os.environ['HOME'],'HOME').strip()
def lang(l):
    print('==',l,flush=True); d=fresh('ref','lang-'+l); json_=json.load(open(W+l+'.json')); say=json_.get('words',json_) if isinstance(json_,dict) else {}
    subprocess.run(['defaults','write','org.vulti.blood.stuck','AppleLanguages','-array',l],check=True); a=App('lang-'+l,[BIN,'window',d]); a.dir=d; a.c('look','light'); a.c('at',60,60); a.c('size',900,652); time.sleep(1)
    w=words(a); print('  the locked home:',w); a.c('shot',f'{E}/pics/lang-{l}.png'); T=lambda x: say.get(x,x); print('  the pack\'s own word for Unlock:',T('Unlock'),'; on the page:',a.has('='+T('Unlock')))
    if a.has('='+T('Got it')): a.press('='+T('Got it'))
    a.press('='+T('Unlock'),.8); drop(a,d+'/picture.png'); a.until(T('Vault name'),15,True); time.sleep(.8); a.click(T('Vault name')+'~0~TextField'); a.type('blood test one'); a.press('='+T('Open'),4)
    w=words(a); print('  after Unlock:',w[:26]); a.c('shot',f'{E}/pics/lang-{l}-list.png'); en=[x for x in w if x in say and say[x]!=x]; print('  English texts left that the language has a word for:',en or 'none'); a.quit(); subprocess.run(['defaults','delete','org.vulti.blood.stuck','AppleLanguages'])
def socks(a): return [l.split()[-1].replace(os.environ['HOME'],'HOME') if l.split()[-1]!='' else l for l in subprocess.run(['lsof','-nP','-a','-U','-p',str(a.pr.pid)],capture_output=True,text=True).stdout.splitlines()[1:] if '/' in l.split(None,7)[-1]]
def fw():
    print('== the app from Contents/Frameworks, with a stand-in at the extension\'s place',flush=True); d=fresh('ref','fw'); a=App('fw',[FW],env={'VULTI_ARGS':'window\t'+d}); a.dir=d; a.c('look','light'); a.c('at',60,60); a.c('size',900,1000); time.sleep(.6)
    m=subprocess.run(['lsof','-nP','-p',str(a.pr.pid)],capture_output=True,text=True).stdout; print('  loaded from the bundle:',sorted({l.split('.app/')[1] for l in m.splitlines() if 'libvulti' in l})); print('  sockets:',[x for x in subprocess.run(['lsof','-nP','-a','-U','-Fn','-p',str(a.pr.pid)],capture_output=True,text=True).stdout.replace(os.environ['HOME'],'HOME').splitlines() if '/' in x])
    print('  the stand-in, locked:',sh(os.path.dirname(os.path.dirname(FW))+'/PlugIns/VultiSafari.appex/Contents/MacOS/VultiSafari')); print('  the same program elsewhere, another identifier:',sh(E+'/client-wrong')); 
    unlock(a); print('  unlocked:',a.until('=Settings',60)); print('  the stand-in, unlocked:',sh(os.path.dirname(os.path.dirname(FW))+'/PlugIns/VultiSafari.appex/Contents/MacOS/VultiSafari'))
    if a.has('=Got it'): a.press('=Got it')
    openrow(a,HOST); time.sleep(2); a.press('=Retire',3); print('  Retire, Lock after',lock_and_time(a)); time.sleep(2); unlock(a); a.until('=Settings',60); there(a,'retire'); a.quit(); time.sleep(1); print('  after its end:',sh(E+'/client-wrong')); second(a)
def plain_doors():
    print('== the app as the owner\'s bundle is made: no extension in it',flush=True); d=fresh('ref','pd'); a=App('pd',[BIN,'window',d]); a.dir=d; time.sleep(1); print('  sockets:',[x for x in subprocess.run(['lsof','-nP','-a','-U','-Fn','-p',str(a.pr.pid)],capture_output=True,text=True).stdout.replace(os.environ['HOME'],'HOME').splitlines() if '/' in x]); print('  safari.sock:',sh(E+'/client-wrong')); a.quit()
for j in sys.argv[1:]: eval(j)
