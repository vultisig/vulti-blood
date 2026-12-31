"""The released Linux app and this one, one after the other on the same desktop: start, processor time, memory. X11, a home folder of its own for each start.
  /usr/bin/python3.12 compare.py RELEASED INSTALLED [rounds]     RELEASED: opt/vulti of its package, unpacked. Needs python3-xlib. Medians"""
import sys,os,time,statistics as st,subprocess
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from desk import Desk
from PIL import Image
from Xlib import display, X
A={"released 26.9":(sys.argv[1]+"/bin/Vulti",(125,90,27)),"blood":(sys.argv[2]+"/bin/vulti-blood",None)}
def procs(root):
    out=[root]; 
    for p in os.listdir('/proc'):
        if p.isdigit():
            try: pp=int(open(f'/proc/{p}/stat').read().rsplit(')',1)[1].split()[1])
            except OSError: continue
            if pp in out and int(p) not in out: out.append(int(p))
    return out
def one(exe,rgb):
    d=Desk('x11'); X11=display.Display(d.env['DISPLAY']); r=X11.screen().root; g=r.get_geometry()
    def grab(): 
        i=r.get_image(0,0,g.width,g.height,X.ZPixmap,0xffffffff); return Image.frombytes('RGB',(g.width,g.height),i.data,'raw','BGRX')
    # Shown: the first screen's button is painted, told by its colour.
    t0=time.time(); a=d.app(exe); shown=None
    while time.time()-t0<30:
        im=grab().resize((g.width//4,g.height//4),0); t=time.time()
        cols=dict((p,c) for c,p in im.getcolors(100000))
        if rgb: n=sum(c for p,c in cols.items() if all(abs(x-y)<6 for x,y in zip(p,rgb)))
        else: n=sum(c for p,c in cols.items() if p[0]>150 and p[1]<40 and p[2]<70)
        if n>300: shown=(t-t0)*1000; break
        time.sleep(0.005)
    time.sleep(max(0,8-(time.time()-t0)))
    ps=procs(a.pid)
    def cpu(): return sum(sum(map(int,open(f'/proc/{p}/stat').read().rsplit(')',1)[1].split()[11:13])) for p in ps if os.path.exists(f'/proc/{p}'))*10
    c0=cpu(); time.sleep(5); idle=cpu()-c0
    pss=0; prv=0
    for p in ps:
        try: s=open(f'/proc/{p}/smaps_rollup').read()
        except OSError: continue
        f=lambda k:int([l for l in s.split('\n') if l.startswith(k)][0].split()[1])/1024
        pss+=f('Pss:'); prv+=f('Private_Dirty:')
    a.terminate(); 
    try: a.wait(8)
    except Exception: a.kill()
    X11.close(); d.close(); time.sleep(1); return shown,c0,idle,pss,prv
R={k:[] for k in A}
for i in range(int(sys.argv[3]) if len(sys.argv)>3 else 5):
    for k,v in A.items(): R[k].append(one(*v))
print("until the button is painted ms | cpu ms in the first 8 s | idle cpu ms in 5 s | PSS MB | private dirty MB")
for k,v in R.items(): print(k,[round(st.median(x),1) for x in zip(*v)],"| all starts",[round(x[0]) if x[0] else None for x in v])
