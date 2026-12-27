#!/usr/bin/env python3
# usage: measure.py OUT.json N ROUNDS name=APPDIR [name=APPDIR ...]
# Per round, per variant: install, one priming launch (discarded, but recorded as "after install"), N cold launches.
# Cold launch = app terminated, 1.5 s rest, `simctl launch`; marks come from the app's stderr (BLOOD_UI_START=1).
import sys, os, time, subprocess, json, statistics, shutil
S='/private/tmp/claude-501/s/190793729218/scratchpad/ios-opt'
U=open(S+'/udid.txt').read().strip()
D=os.path.expanduser('~/Library/Developer/CoreSimulator/Devices/%s/data'%U)
ERR=D+'/tmp/vbopt-err.txt'; BID='org.vulti.blood.opt'
def sim(*a, env=None, check=False):
    e=dict(os.environ); e.update(env or {})
    return subprocess.run(['xcrun','simctl',*a],env=e,capture_output=True,text=True)
def launch():
    sim('terminate',U,BID); time.sleep(1.5)
    try: os.remove(ERR)
    except FileNotFoundError: pass
    t0=time.time()
    r=sim('launch','--stderr=/tmp/vbopt-err.txt',U,BID,env={'SIMCTL_CHILD_BLOOD_UI_START':'1'})
    t1=time.time()
    marks={}
    for _ in range(300):
        try: txt=open(ERR).read()
        except FileNotFoundError: txt=''
        if os.environ.get('VB_END','drawn by the GPU') in txt: break
        time.sleep(0.05)
    else: return None
    for l in txt.splitlines():
        if l.startswith('start '):
            _,ms,us,step=l.split(' ',3); marks[step]=(float(ms),int(us))
    END=os.environ.get('VB_END','first frame: drawn by the GPU')
    g=marks[END]; d={k:v[0] for k,v in marks.items()}
    def dl(x,y): return d.get(y,0)-d.get(x,0)
    return {'proc_to_gpu_ms':g[0],'cmd_to_gpu_ms':(g[1]/1e6-t0)*1000,'premain_ms':d.get('host: main entered',0),
            'main_to_window_ms':dl('host: main entered','host: window up'),'blood_open_ms':dl('host: before blood_ios_open','host: blood_ios_open done'),
            'window_to_handed_ms':dl('host: window up','first frame: handed over'),'shaders_font_ms':dl('Metal: the queue','the first font'),
            'proc_to_handed_ms':d.get('first frame: handed over',0),'marks':d}
out,N,R=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]); V=[a.split('=',1) for a in sys.argv[4:]]
res={n:{'after_install':[],'cold':[]} for n,_ in V}
for r in range(R):
    for n,d in V:
        sim('terminate',U,BID); i=sim('install',U,d+'/VB.app')
        if i.returncode: print('INSTALL FAIL',n,i.stderr); sys.exit(1)
        p=launch()
        if p is None: print('LAUNCH FAIL',n); sys.exit(2)
        res[n]['after_install'].append(p); time.sleep(2.5)
        if r==R-1 or True:
            sim('io',U,'screenshot',d+'/shot.png')
        for k in range(N):
            m=launch()
            if m is None: print('LAUNCH FAIL',n); sys.exit(2)
            res[n]['cold'].append(m)
sim('terminate',U,BID)
def summ(xs,key):
    v=sorted(x[key] for x in xs); return {'median':round(statistics.median(v),1),'min':round(v[0],1),'max':round(v[-1],1),'n':len(v)}
keys=[k for k in next(iter(res.values()))['cold'][0] if k!='marks']
S_={n:{k:{key:summ(res[n][k],key) for key in keys} for k in res[n]} for n in res}
json.dump({'raw':res,'summary':S_,'load':os.getloadavg()},open(out,'w'),indent=1)
for n in S_:
    c=S_[n]['cold']; a=S_[n]['after_install']
    f=lambda x:'%.0f [%.0f..%.0f]'%(x['median'],x['min'],x['max'])
    print('%-12s n=%d proc->gpu %s | cmd->gpu %s | premain %s | main->window %.0f | open %.1f | window->handed %.0f | afterInstall proc->gpu %.0f'%(
      n,c['proc_to_gpu_ms']['n'],f(c['proc_to_gpu_ms']),f(c['cmd_to_gpu_ms']),f(c['premain_ms']),c['main_to_window_ms']['median'],c['blood_open_ms']['median'],c['window_to_handed_ms']['median'],a['proc_to_gpu_ms']['median']))
print('load',os.getloadavg())
