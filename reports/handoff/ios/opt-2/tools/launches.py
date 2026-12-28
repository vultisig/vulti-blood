#!/usr/bin/env python3
# usage: launches.py fresh|cold OUT.json ROUNDS name=FOLDER ...     FOLDER holds "Vulti Blood Screens.app", built with the marks (marks.patch).
# fresh: by turns, each variant: uninstall (empty container, empty Metal cache), install, launch. One launch a turn.
# cold:  by turns, each variant: install over, one launch thrown away, 5 launches (app ended, 1.5 s rest).
# The time: from the kernel making the process to the first frame's command buffer completing ("first frame: drawn by the GPU").
# After each fresh launch, and after the thrown-away one of cold, a picture into FOLDER/shots-<mode>/.
import sys, os, time, subprocess, json, statistics, hashlib
U='6C4D9481-95BB-478B-A3B5-1ACC44CABD60'; BID='org.vulti.blood'; APP='Vulti Blood Screens.app'
D=os.path.expanduser('~/Library/Developer/CoreSimulator/Devices/%s/data'%U); ERR=D+'/tmp/vbopt2-err.txt'
END='first frame: drawn by the GPU'
def sim(*a, env=None):
    e=dict(os.environ); e.update(env or {})
    return subprocess.run(['xcrun','simctl',*a],env=e,capture_output=True,text=True)
def launch():
    try: os.remove(ERR)
    except FileNotFoundError: pass
    r=sim('launch','--stderr=/tmp/vbopt2-err.txt',U,BID,env={'SIMCTL_CHILD_BLOOD_UI_START':'1'})
    assert r.returncode==0, r.stderr
    txt=''
    for _ in range(400):
        try: txt=open(ERR).read()
        except FileNotFoundError: txt=''
        if END in txt: break
        time.sleep(0.05)
    else: raise SystemExit('no first frame: '+txt[-400:])
    m={}
    for l in txt.splitlines():
        if l.startswith('start '):
            _,ms,step=l.split(' ',2); m[step]=float(ms)
    return m
def shot(d,mode,i):
    os.makedirs('%s/shots-%s'%(d,mode),exist_ok=True); p='%s/shots-%s/%02d.png'%(d,mode,i)
    sim('io',U,'screenshot',p); return hashlib.sha256(open(p,'rb').read()).hexdigest()
mode,out,R=sys.argv[1],sys.argv[2],int(sys.argv[3]); V=[a.split('=',1) for a in sys.argv[4:]]
res={n:{'runs':[],'shots':[],'load':[]} for n,_ in V}
for r in range(R):
    for n,d in V:
        sim('terminate',U,BID)
        if mode=='fresh': sim('uninstall',U,BID); time.sleep(1)
        assert sim('install',U,d+'/'+APP).returncode==0
        time.sleep(1.5); res[n]['load'].append(os.getloadavg()[0])
        m=launch(); time.sleep(2.5); res[n]['shots'].append(shot(d,mode,r))
        if mode=='fresh': res[n]['runs'].append(m)
        else:
            for k in range(5):
                sim('terminate',U,BID); time.sleep(1.5); res[n]['runs'].append(launch())
sim('terminate',U,BID)
json.dump(res,open(out,'w'),indent=1)
def med(v): v=sorted(v); return '%.0f [%.0f..%.0f]'%(statistics.median(v),v[0],v[-1])
for n in res:
    x=res[n]['runs']
    sh=[a['beside: the shaders and the first pipeline']-a['beside: the device'] for a in x]
    print('%-8s %s n=%d  process->GPU ms: %s | shaders+first pipeline ms: %s | pictures: %d kinds | load %.1f..%.1f'%(
        n,mode,len(x),med([a[END] for a in x]),med(sh),len(set(res[n]['shots'])),min(res[n]['load']),max(res[n]['load'])))
print('pictures over all variants:',len({s for n in res for s in res[n]['shots']}),'kinds; load now',os.getloadavg())
