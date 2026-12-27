import re,sys,collections,statistics as st
O='SCRATCH/'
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
    data={n:load(f) for n,f in (('before','before.txt'),('after','after.txt'),('Swift','swift.txt'))}
    # Round 1 of `before` ran while a film of mine was being made: the run made again takes its place.
    data['before'][0]=load('before-1again.txt')[0]
    sp=load('before-spin.txt'); sp[0]=load('before-spin-1again.txt')[0]
    for r,x in zip(data['before'],sp): r['spin']=x['spin']
    scenes=list(data['after'][0])
    for s in scenes:
        print('\n**%s**\n\n| Program | Measure | Run 1 | Run 2 | Run 3 | Median |\n|---|---|---|---|---|---|'%s)
        for n,runs in data.items():
            if s not in runs[0]: print('| %s | no such scene | | | | |'%n); continue
            for k in runs[0][s]:
                v=[r[s][k] for r in runs]
                print('| %s | %s | %s | %s |'%(n,k,' | '.join(fmt(x) for x in v),fmt(v[0]) if k=='src' or '-' in v else med(v)))
