# inputs.py sw|bl [parts] : the same input states on both sides, light and dark, at 900 x 652
import sys; from drv import *
S=sys.argv[1]; parts=sys.argv[2:] or ['locked','list','login','new']; O=f'{E}/ishots/{S}'
def sw(name,locked=False):
    os.environ['PK']=f'{E}/p.{name}'
    a=App(name,['/bin/zsh',E+'/sw/run.sh',name,E+('/sw/holdlocked.txt' if locked else '/sw/hold.txt'),'400'])
    a.c('look','light'); a.c('at',60,60)
    if not locked: a.until('=Settings',40); time.sleep(2)
    a.c('size',900,652); time.sleep(.8); return a
def op(name,locked=False):
    if S=='sw': return sw(name,locked)
    a=blood(name,'base')
    if a.has('=Got it'): a.press('=Got it')
    if not locked: unlock(a)
    return a
def snap(a,n,poke=True,cmd='shot'):
    for l in ('dark','light'):
        a.c('look',l); time.sleep(.6); r=a.c(cmd,f'{O}/{n}-{l}.png')
        if S=='bl': time.sleep(.2); r=a.c(cmd,f'{O}/{n}-{l}.png')
    a.c('frames',f'{O}/{n}.tsv'); print(n,r,'|',a.c('focus').replace('\n',' ')[:90],flush=True)
if S=='sw': App.type=lambda s,t,w=.4: (print('   ',s.c('insert',t)), time.sleep(w))
def off(a): a.c('hover','3,645'); time.sleep(.3)
def hold(a,t,n):
    a.c('hover',t); time.sleep(.5); snap(a,n+'-hover'); a.c('down',t); time.sleep(.4); snap(a,n+'-pressed')
    a.c('hover','3,645'); a.c('up','3,645'); time.sleep(.5)
def menu(a,t,n):
    a.c('press',t) if S=='bl' else a.c('click',t); time.sleep(1); print(n,'items',a.c('menuitems') if S=='sw' else '')
    snap(a,n,cmd='shotmenu' if S=='sw' else 'shot')
    if S=='sw': a.c('menuclose')
    else: a.key(53)
    time.sleep(.6)
if 'locked' in parts:
    a=op('lk'+S,True); snap(a,'locked-idle'); f='Site, App or File~0~TextField'
    a.click(f,.6); off(a); snap(a,'get-focus'); a.type('oakshop.example'); off(a); snap(a,'get-typed')
    hold(a,'=Get','get'); hold(a,'=Unlock','unlock'); hold(a,'=Add','plus')
    menu(a,'=Add','plus-menu'); None; a.quit()
if 'list' in parts:
    a=op('li'+S); off(a); snap(a,'list-idle')
    hold(a,'Password health~0~Button','row'); hold(a,'=Settings','toolbar'); hold(a,'=Lock','lock'); hold(a,'=Back up','word'); hold(a,'=shared','segment'); (a.press if S=='bl' else a.click)('=ref vault',1)
    menu(a,'=Sort','sort-menu'); menu(a,'=Add','add-menu'); menu(a,'=Show' if S=='bl' else 'Show / Filter','show-menu')
    a.click('Search~0~TextField',.6); off(a); snap(a,'search-focus'); a.type('lark'); time.sleep(.8); off(a); snap(a,'search-typed'); a.quit()
if 'login' in parts:
    a=op('lo'+S); a.click('Search~0~TextField',.5); a.type('fernmail'); time.sleep(.8); a.press('fernmail.example~0~Button',1.4); off(a); snap(a,'login-idle')
    hold(a,'=Edit','edit'); hold(a,'=Copy username','copyicon'); a.press('=Reveal',.8); off(a); snap(a,'secret-shown')
    for _ in range(12): a.c('wheel','450,400',-300); time.sleep(.1)
    off(a); snap(a,'toggles-off'); (a.press('Shared~0~CheckBox',1) if S=='bl' else a.click('0~0~CheckBox',1)); off(a); snap(a,'toggle-on'); (a.press('Shared~0~CheckBox',1) if S=='bl' else a.click('1~0~CheckBox',1)); hold(a,'=Retire','retire')
    a.press('=Delete',1.4); snap(a,'alert'); snap(a,'alert-page',cmd='shotmain'); a.press('=Cancel',1.2); a.quit()
if 'new' in parts:
    a=op('nw'+S)
    if S=='bl': a.press('=Add',.8); a.press('=Login',1.6)
    else:
        a.c('click','=Add'); time.sleep(1); print(a.c('menupick','Login')); time.sleep(1.8)
    snap(a,'sheet-first'); snap(a,'sheet-page',cmd='shotmain'); a.c('frames',O+'/sheet.tsv')
    F=[l.split('\t') for l in open(O+'/sheet.tsv')]; T=[(float(x[4])+float(x[6])/2,float(x[5])+float(x[7])/2) for x in F if x[1]=='AXTextField']; print(len(T),'fields')
    def go(i): a.c('click',f'{T[i][0]:.0f},{T[i][1]:.0f}'); time.sleep(.6)
    def rest(): a.c('hover','3,3'); time.sleep(.3)
    go(0); rest(); snap(a,'sheet-site-focus'); a.type('maple.example'); rest(); snap(a,'sheet-site-typed')
    go(1); a.type('ada@example.com'); go(2); rest(); snap(a,'sheet-password-focus'); a.type('Test-waiting!plume 44'); rest(); snap(a,'sheet-password-typed'); a.press('=Reveal',.8); rest(); snap(a,'sheet-password-shown')
    go(3); a.type('A note'); rest(); snap(a,'sheet-notes-typed')
    (a.press('Quick access~0~CheckBox',.9) if S=='bl' else a.click('1~0~CheckBox',.9)); rest(); snap(a,'sheet-toggle-off')
    hold(a,'=Save','save'); hold(a,'=Cancel','cancel')
    menu(a,'No label~0~PopUp','label-menu'); a.press('=Enter setup key',1.6); snap(a,'code-sheet'); a.type('!!!'); time.sleep(.4); snap(a,'code-typed'); print([l.split('\t')[1:4] for l in a.c('frames',O+'/code.tsv').splitlines()][:1])
    a.quit()
if 'code' in parts:
    a=op('cd'+S)
    if S=='bl': a.press('=Add',.8); a.press('=Login',1.6)
    else: a.c('click','=Add'); time.sleep(1); a.c('menupick','Login'); time.sleep(1.8)
    a.press('=Enter setup key',1.8)
    if S=='bl': a.click('Setup key or otpauth~0~TextField',.6)
    a.type('!!!'); time.sleep(.4); snap(a,'code-typed'); a.press('=Add~0~Button',1.6) if S=='sw' else a.press('=Add',1.6); snap(a,'code-error'); print(open(O+'/code-error.tsv').read()[-900:]); a.quit()
