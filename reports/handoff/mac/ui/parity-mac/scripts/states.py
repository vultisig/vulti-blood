# states.py default|small [part...] : every state of the reference that the Blood app has, light and dark, window-only pictures and frames
import sys,re
from drv import *
size=sys.argv[1]; parts=sys.argv[2:] or ['w1','w2','w3','w4','w5','w6','setup']
W=900 if size=='default' else 460; sfx='' if size=='default' else '-small'
def off(a): a.c('hover','3,640' if W==900 else '3,600'); time.sleep(.25)
PX=subprocess.Popen([E+'/pixc'],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True)
def pixel(f,x,y):
    PX.stdin.write(f'at\t{f}\t{x}\t{y}\n'); PX.stdin.flush(); r=PX.stdout.readline().split()[0]
    return sum(int(r[i:i+2],16) for i in (1,3,5))//3 if r!='-' else -1
def snap(a,st,w=.5):
    time.sleep(w); off(a)
    for look in ('dark','light'):
        a.c('look',look); time.sleep(.5); f=f'{E}/shots/{st}-{look}{sfx}.png'
        for n in range(12):
            off(a); g=f'{E}/log/snap{size}{time.time_ns()}.png'; r=a.c('shot',g); v=pixel(g,6,300); ok=r.startswith(f'{W*2}x') and (v>95 if look=='light' else v<60)
            if ok: break
            os.remove(g); a.c('hover','300,3'); time.sleep(.4)
        if os.path.exists(g): os.replace(g,f)
        if not ok: print('   BAD PICTURE',st,look,r,v)
        if look=='light': a.c('frames',f'{E}/tree/{st}{sfx}.tsv')
    print(st,r,flush=True)
def bottom(a,at=None):
    at=at or f'{W//2},400'
    for _ in range(6): a.c('wheel',at,-5000); time.sleep(.12)
    off(a); time.sleep(.8)
def top(a,at=None):
    at=at or f'{W//2},400'
    for _ in range(6): a.c('wheel',at,5000); time.sleep(.12)
    off(a); time.sleep(.6)
def half(a,at,n):
    a.c('wheel',at,-n); time.sleep(.2); a.c('wheel',at,0); off(a); time.sleep(.8)
def search(a,t):
    a.click('Search~0~TextField'); a.key(0,'c','a',w=.2); a.key(51,w=.3)
    if t: a.type(t); 
    time.sleep(.7)
def where(a,t):
    """The middle of the first button whose words begin so."""
    f=f'{E}/log/where{size}.tsv'; a.c('frames',f)
    for l in open(f):
        c=l.rstrip('\n').split('\t')
        if c[1] in ('AXButton','AXRow') and c[3].startswith(t): return float(c[5])+float(c[7])/2
def row(a,t,at=None,lo=130,hi=None,w=1.3):
    """Scrolls until the button is wholly in sight, and presses it: one that is out of sight takes no press."""
    at=at or f'{W//2},400'; hi=hi or a.h-110; top(a,at)
    for i in range(40):
        y=where(a,t)
        if y is not None and lo<y<hi: return a.press(t+'~0~Button',w)
        a.c('wheel',at,-150 if y is None or y>hi else 60); time.sleep(.12); a.c('wheel',at,0); a.c('hover',at); time.sleep(.35)
    print('   no row',t)
def back(a): a.press('=Back',1.1)
def start(part,h=652,vault='base'):
    a=blood(f'{part}-{size}',vault,size=(W,h)); a.h=652; return a
def menu(a,b,item,w=1.1): a.press('='+b,.7); a.press(item,w)
if 'w1' in parts:
    a=start('w1'); unlock(a); snap(a,'list'); bottom(a); snap(a,'list-scrolled'); top(a)
    a.press('=Sort',.8); snap(a,'x-menu-sort'); a.press('=Label',1); snap(a,'list-by-label')
    menu(a,'Sort','=Recently changed'); snap(a,'list-by-changed'); menu(a,'Sort','=Name')
    a.press('=Show',.8); snap(a,'x-menu-show'); a.key(53,w=.8); a.press('=Add',.8); snap(a,'x-menu-add'); a.key(53,w=.8)
    search(a,'lark'); snap(a,'list-search'); search(a,'zzz'); snap(a,'list-search-none'); search(a,'')
    a.press('=shared',1); snap(a,'list-shared'); a.press('=decoy',1); snap(a,'list-decoy'); a.press('=ref vault',1)
    row(a,'fernmail.example'); snap(a,'login'); bottom(a); snap(a,'login-scrolled')
    top(a); a.press('=Edit',1.4); snap(a,'login-edit'); bottom(a,f'{W//2},330'); snap(a,'login-edit-scrolled'); a.press('=Cancel',1.2)
    bottom(a); a.press('=Delete',1.4); snap(a,'login-delete-ask'); a.press('=Cancel',1); back(a)
    for h,s in (('oakshop.example','login-health-reused'),('cedarclub.example','login-health-weak'),('willownews.example','login-health-old'),('larktravel.example','login-code'),('ivykeys.example','login-passkey')):
        row(a,h); snap(a,s); back(a)
    row(a,'harbour.example'); snap(a,'site-accounts'); back(a)
    for h,s in (('Test Bank Visa','card'),('TestNet','wifi'),('Ada Passport','id'),('Test API','secret')):
        row(a,h); snap(a,s); back(a)
    menu(a,'Sort','=Retired'); snap(a,'x-list-retired'); row(a,'hazelclosed.example'); snap(a,'login-retired')
    a.quit()
if 'w2' in parts:
    a=start('w2'); unlock(a); top(a); a.press('Password health',2); snap(a,'health'); bottom(a); snap(a,'health-scrolled'); top(a)
    a.press('Weak~0~Button',1.2); snap(a,'health-weak'); back(a)
    if not a.has('Reused~0~Button'): a.press('Password health',1.2)
    a.press('Reused~0~Button',1.2); snap(a,'health-reused'); back(a)
    if a.has('=Back'): back(a)
    row(a,'oakshop.example'); a.press('Also used on',1.2); snap(a,'login-reused-with'); back(a)
    if a.has('=Back'): back(a)
    top(a); snap(a,'x-list-after-health'); a.press('=Files~0~Radio',1.1); snap(a,'files'); a.press('Papers',1.2); snap(a,'files-folder')
    a.press('Contract',1.2); snap(a,'file'); a.press('=Edit',1.4); snap(a,'file-edit'); a.press('=Cancel',1.2); back(a)
    a.press('Meeting notes',1.3); snap(a,'note'); back(a); a.press('Back to',1.1)
    def rowmenu(n):
        a.c('rclick','Papers'); time.sleep(.9); print('   row menu:',a.c('menuitems'))
        for _ in range(n): a.key(125,w=.15)
        a.key(36,w=1.5)
    rowmenu(1); snap(a,'rename-folder'); a.press('=Cancel',1.2)
    rowmenu(2); snap(a,'delete-folder-ask'); a.press('=Cancel',1.2)
    a.press('=Add',.8); snap(a,'x-menu-add-files'); a.press('=New Folder',1.4); snap(a,'new-folder'); a.click('Folder name',.5); a.type('Travel'); a.press('=Create',1.2)
    a.press('Travel',1.2); snap(a,'files-folder-empty'); menu(a,'Add','=New Note',1.4); snap(a,'note-new'); back(a)
    a.c('files',E+'/x/Receipt.txt'); time.sleep(1.6); snap(a,'file-new'); a.quit()
if 'w3' in parts:
    a=start('w3'); unlock(a)
    menu(a,'Add','Import Codes',1.4); snap(a,'import-codes'); a.press('=Cancel',1.2)
    a.press('=Add',.8); print(a.c('has','Login')); a.press('=Login',1.4); snap(a,'login-new'); bottom(a,f'{W//2},330'); snap(a,'login-new-scrolled')
    a.press('Enter setup key',1.4); snap(a,'code-setup-key'); a.press('=Cancel',1.2)
    if a.has('=Cancel'): a.press('=Cancel',1.2)
    for n,s in (('=Card','card-new'),('=ID','id-new'),('=Wi-Fi','wifi-new')):
        a.press('=Add',.8); a.press(n,1.4); snap(a,s); a.press('=Cancel',1.2)
    a.quit()
    # The open vault's + menu has no Secret key (list.blood:379): the locked home's has.
    a=start('w3b')
    if a.has('=Got it'): a.press('=Got it')
    a.press('=Add',.8); snap(a,'x-menu-add-locked'); a.press('=Secret key',1.4); snap(a,'secret-new'); a.press('=SSH key',1.3); snap(a,'ssh-new'); a.quit()
if 'w4' in parts:
    a=start('w4'); unlock(a); a.press('=Settings',1.4); snap(a,'settings')
    at=f'{W//2},350'; half(a,at,500); snap(a,'settings-middle'); bottom(a,at); snap(a,'settings-bottom'); top(a,at)
    def sub(n): row(a,n,at,150,530)
    sub('Sharing'); snap(a,'sharing'); print(open(f'{E}/tree/sharing{sfx}.tsv').read().count('AX')); a.press('Logins~0~Button',1.3); snap(a,'sharing-logins'); a.press('=Back',1.1); a.press('=Back',1.1)
    sub('Activity'); snap(a,'activity'); a.press('=Back',1.1); sub('Backup and export'); snap(a,'backup-export')
    a.press('Export passwords as CSV',1.3); snap(a,'export-csv-ask'); a.press('=Cancel',1.1); a.press('=Back',1.1)
    sub('Delete vault'); snap(a,'delete-vault-ask'); a.press('=Cancel',1.2)
    sub('Edit'); snap(a,'rename-vault'); a.quit()
if 'w5' in parts:
    a=start('w5',632); 
    if W==900: a.c('size',900,652)
    time.sleep(.5)
    if a.has('=Got it'): a.press('=Got it')
    snap(a,'home-locked'); a.press('=Unlock',1.2); snap(a,'open-with-key'); drop(a,a.dir+'/picture.png'); a.until('Vault name',15,True); snap(a,'open-with-key-name',1); a.press('=Cancel',1.2)
    a.click('Site, App or File',.5); a.type('oakshop.example'); snap(a,'x-get-typed'); a.press('=Get',1.8); snap(a,'home-found'); a.press('=Edit',1.4); snap(a,'login-edit-locked')
    a.click('Username~0~TextField',.5); a.key(0,'c','a'); a.type('ada.two'); a.press('=Save',1.6)
    a.click(('Site, App or File' if a.has('Site, App or File') else 'oakshop')+'~0~TextField',.5); a.key(0,'c','a'); a.type('rowanpay.example'); a.press('=Get',1.8); snap(a,'home-none'); a.press('=Add',1.4); snap(a,'login-new-locked')
    print(a.c('focus')); a.click('Username~0~TextField',.4); a.type('ada'); a.click('Password~0~TextField',.4); a.type('Test-waiting!plume 44 nest'); a.press('=Save',1.6); snap(a,'x-locked-saved')
    a.click(('Site, App or File' if a.has('Site, App or File') else 'rowanpay')+'~0~TextField',.5); a.key(0,'c','a'); a.key(51); time.sleep(.8); a.c('size',W,652); unlock(a); snap(a,'list-pending'); a.press('to review',1.3); snap(a,'pending'); a.quit()
if 'w6' in parts:
    a=start('w6'); unlock(a); a.press('Help: Your vault',1.4); snap(a,'help'); a.quit()
if 'setup' in parts:
    os.makedirs(E+'/vaults/none',exist_ok=True); a=start('setup',632 if W==460 else 652,'none')
    if a.has('=Got it'): snap(a,'x-first-help'); a.press('=Got it')
    snap(a,'home-no-vault'); a.press('=Add vault',1.3); snap(a,'add-vault-setup'); a.press('This computer, a picture key',1.3); snap(a,'add-vault-name')
    a.click('Vault name~0~TextField',.5); a.type('ref vault'); a.click('Vault name again~0~TextField',.5); a.type('ref vault'); a.press('Create vault',2); a.until('Passphrase',10,True); snap(a,'emergency-form')
    a.click('Passphrase~0~TextField',.5); a.type('test phrase nine lamps'); a.click('Repeat passphrase~0~TextField',.5); a.type('test phrase nine lamps'); a.press('Make code',2); a.until('=Next',20,True); a.press('=Next',2.5); a.until('picture 3',10,True); snap(a,'picture-gallery',15)
    a.press('picture 3',2); 
    for _ in range(100):
        a.c('hover','700,600'); time.sleep(.4)
        if a.c('has','Check both').startswith('yes') and not a.c('has','Check both').endswith('disabled'): break
    a.press('Check both',1.5); snap(a,'check-key'); a.quit()
if 'extra' in parts:
    a=start('extra',652,'empty'); unlock(a); snap(a,'list-empty'); a.quit()
