"""steps.py NAME...: the step times of a two-device app run, from its two logs (one clock: uptime)"""
import re,sys
def base(l): return int(re.search(r'at (\d+) started',l[0]).group(1))
def at(l,pat,n=0,start=False):
    h=[x for x in l if re.match(r' *\d+  ',x) and pat in x]
    t=base(l)+int(h[n].split()[0])
    return t-int(re.search(r'  (\d+) ms ',h[n]).group(1)) if start else t
for n in sys.argv[1:]:
    a,b=[[x for x in open(f'{sys.path[0]}/runs/{n}-{k}.log').read().split('\n')] for k in 'AB']
    a=a[next(i for i,x in enumerate(a) if ' started,' in x):]; b=b[next(i for i,x in enumerate(b) if ' started,' in x):]
    c=re.findall(r'connected over (\w+), (\d+) ms','\n'.join(b))
    print(n,'| connected',c,'| pair: code read to both done',max(at(a,'wait emergencyformtrue'),at(b,'wait emergencyformtrue'))-at(b,'drop pair',0,True),
      '| unlock: code read to B open',at(b,'wait unlocked',1)-at(b,'drop unlockm',0,True),
      '| A saves, B has it',at(b,'waitentries 3')-at(a,'press Save',1 if 'Saved on' in '\n'.join(a) else 0,True),
      '| B saves, A has it',at(a,'waitentries 4')-at(b,'press Save',1,True),'| B changes, A has it',at(a,'waitentry copper')-at(b,'press Save',2,True),
      '| fresh sketches',sum('fresh sketch' in x for x in a+b),'| linked',re.findall(r'linked Test Mac \w \((\w+)\)','\n'.join(a+b)))
