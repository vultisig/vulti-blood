import re,sys,collections,statistics as st
O='SCRATCH/mac3/e50/'
def load(f):
    runs=[];cur=None;seen=set()
    for l in open(O+f):
        m=re.match(r'== (\S+)',l)
        if m:
            s=m[1]
            if not runs or s in runs[-1]: runs.append({})
            cur=runs[-1][s]={}; continue
        if cur is None: continue
        m=re.match(r'frames (\d+) lost (\d+)(?: unchanged (\d+))? intervals (\d+)',l)
        if m: cur['frames']=m[1];cur['lost']=m[2];cur['unchanged']=m[3] or '-';cur['intervals']=m[4];cur['src']='display' if '(display)' in l else 'handed over' if 'handed' in l else 'main thread'; continue
        m=re.match(r'over-8.3ms (\d+) over-16.7ms (\d+)',l)
        if m: cur['over-8.3']=m[1];cur['over-16.7']=m[2]; continue
        m=re.match(r'([\w-]+) ([\d.]+) ([\d.]+) ([\d.]+)',l)
        if m: cur[m[1]]=(m[2],m[3],m[4]); continue
        m=re.match(r'allocations: most in a frame (\d+), frames with any (\d+)',l)
        if m: cur['allocs most/frames']=(m[1],m[2])
    return runs
def med(v):
    if isinstance(v[0],tuple): return ' / '.join(('%.3f' if '.' in v[0][i] else '%g')%st.median(float(x[i]) for x in v) for i in range(len(v[0])))
    return '%g'%st.median(float(x) for x in v)
fmt=lambda x:' / '.join(x) if isinstance(x,tuple) else x
if __name__=='__main__':
    data={n:load(f) for n,f in (('before','before.txt'),('new','new.txt'),('Swift','swift.txt'))}
    if len(sys.argv)>1: data={n:load(f) for n,f in (('before','push-before.txt'),('new','push-new.txt'),('Swift','push-swift.txt'))}
    scenes=list(data['new'][0])
    print('| Scene | Program | Frames | Unchanged | Over 8.3 | Over 16.7 | Judder p99 | Latency median | Latency p99 | Work median |\n|---|---|---|---|---|---|---|---|---|---|')
    for s in scenes:
        for n,runs in data.items():
            if s not in runs[0]: continue
            g=lambda k,i=None:' / '.join((r[s].get(k,'-') if i is None else '%g'%round(float(r[s][k][i]),2) if k in r[s] else '-') for r in runs)
            print('| %s | %s | %s | %s | %s | %s | %s | %s | %s | %s |'%(s,n,g('frames'),g('unchanged'),g('over-8.3'),g('over-16.7'),g('judder',1),g('latency',0),g('latency',1),g('work',0)))
