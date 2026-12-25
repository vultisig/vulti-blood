# Start, first answer, memory (macOS). measure.py <original> <blood> <scratch folder>; VB_AGENTNET_KT as for run.sh.
import subprocess,time,sys,os,resource,statistics as S,shutil,json,re
O=sys.argv[3]
P={'original':sys.argv[1],'blood':sys.argv[2]}
print('load before',os.getloadavg(),'cpus',os.cpu_count())
def usage(cmd,inp=None):
    t=time.time(); r=subprocess.run(['/usr/bin/time','-l']+cmd,input=inp,capture_output=True,text=True); w=time.time()-t
    e=r.stderr; m=int(re.search(r'(\d+)\s+maximum resident',e)[1]); f=int(re.search(r'(\d+)\s+peak memory footprint',e)[1])
    c=re.search(r'([\d.]+) real\s+([\d.]+) user\s+([\d.]+) sys',e); assert r.returncode==0,e[:300]
    return w*1000,(float(c[2])+float(c[3]))*1000,m/2**20,f/2**20
dirs={}
for n,p in P.items():
    d=f'{O}/m-{n}'; shutil.rmtree(d,ignore_errors=True); subprocess.run([p,'--dir',d,'--name','T','status'],check=True,capture_output=True); dirs[n]=d
res={}
for i in range(11):
    for n,p in P.items():
        res.setdefault((n,'--version'),[]).append(usage([p,'--version']))
        res.setdefault((n,'status'),[]).append(usage([p,'--dir',dirs[n],'status']))
        q=subprocess.Popen([p,'--dir',dirs[n],'mcp'],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,text=True)
        t=time.time()
        q.stdin.write('{"jsonrpc":"2.0","id":1,"method":"ping"}\n'); q.stdin.flush(); q.stdout.readline(); a=(time.time()-t)*1000
        time.sleep(2); rss=int(subprocess.run(['ps','-o','rss=','-p',str(q.pid)],capture_output=True,text=True).stdout)/1024
        q.stdin.close(); q.wait(); res.setdefault((n,'mcp first answer; idle memory'),[]).append((a,float('nan'),rss,float('nan')))
for k,v in res.items():
    c=list(zip(*v)); print(k, 'n',len(v),'wall ms median %.0f min %.0f max %.0f | cpu ms median %.0f | rss MB %.1f | footprint MB %.1f'%(S.median(c[0]),min(c[0]),max(c[0]),S.median(c[1]),S.median(c[2]),S.median(c[3])))
print('load after',os.getloadavg())
