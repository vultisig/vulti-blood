#!/usr/bin/env python3
# usage: fresh.py OUT.json ROUNDS name=APPDIR ...   First launch after a FRESH install (app uninstalled first: empty container, empty Metal shader cache).
import sys, os, time, subprocess, json, statistics
S='/private/tmp/claude-501/s/190793729218/scratchpad/ios-opt'
U=open(S+'/udid.txt').read().strip()
D=os.path.expanduser('~/Library/Developer/CoreSimulator/Devices/%s/data'%U)
ERR=D+'/tmp/vbopt-err.txt'; BID='org.vulti.blood.opt'
def sim(*a, env=None):
    e=dict(os.environ); e.update(env or {})
    return subprocess.run(['xcrun','simctl',*a],env=e,capture_output=True,text=True)
out,R=sys.argv[1],int(sys.argv[2]); V=[a.split('=',1) for a in sys.argv[3:]]
res={n:[] for n,_ in V}
for r in range(R):
    for n,d in V:
        sim('terminate',U,BID); sim('uninstall',U,BID); time.sleep(1)
        assert sim('install',U,d+'/VB.app').returncode==0
        time.sleep(1.5)
        try: os.remove(ERR)
        except FileNotFoundError: pass
        t0=time.time(); sim('launch','--stderr=/tmp/vbopt-err.txt',U,BID,env={'SIMCTL_CHILD_BLOOD_UI_START':'1'})
        for _ in range(400):
            try: txt=open(ERR).read()
            except FileNotFoundError: txt=''
            if 'drawn by the GPU' in txt: break
            time.sleep(0.05)
        m={}
        for l in txt.splitlines():
            if l.startswith('start '):
                _,ms,us,step=l.split(' ',3); m[step]=float(ms)
        res[n].append(m); time.sleep(2.5)
        if r==R-1: sim('io',U,'screenshot',d+'/shot-fresh.png')
sim('terminate',U,BID)
json.dump(res,open(out,'w'),indent=1)
for n in res:
    g=sorted(x['first frame: drawn by the GPU'] for x in res[n]); w=sorted(x['host: window up'] for x in res[n])
    sh=sorted(x['the first font']-x['host: blood_ios_open done'] for x in res[n])
    print('%-10s n=%d fresh proc->gpu med %.0f [%.0f..%.0f] | window up %.0f | open->first font (device+shaders+pipeline) med %.0f [%.0f..%.0f]'%(n,len(g),statistics.median(g),g[0],g[-1],statistics.median(w),statistics.median(sh),sh[0],sh[-1]))
print('load',os.getloadavg())
