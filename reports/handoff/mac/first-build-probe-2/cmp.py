import sys,statistics as st,collections
S='/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a2/baseline-time/'
import glob
B=glob.glob('/Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time/results/*')
def load(f):
    d=collections.defaultdict(list); l=collections.defaultdict(list)
    for r in open(f):
        p=r.rstrip('\n').split('\t')
        if len(p)<6: continue
        k=(p[0],p[3],p[4]); d[k].append(float(p[5])); l[(p[0],p[3])].append(float(p[2]))
    return d,l
print(B)
o,lo=load(S+'off1/results.tsv'); n,ln=load(S+'on1/results.tsv')
f=lambda v:', '.join(f'{x:.2f}' if x<10 else f'{x:.0f}' for x in v)
for k in o:
    print('|'.join(k),'| off',f(o[k]),'| med',f([st.median(o[k])]),'| on',f(n.get(k,[])),'| med',f([st.median(n[k])]) if k in n else '-')
print({k:(min(v),max(v)) for k,v in lo.items()}); print({k:(min(v),max(v)) for k,v in ln.items()})
