"""pausecount.py CSV: letters after each kind of rest, counted from the recorded frames, beside the plan of the scene"""
import csv,sys
for f in sys.argv[1:]:
    r=[q for q in csv.DictReader(open(f))]; was=0; c={}
    k={'zero':0,'never':0,'unchanged':0}
    for q in r:
        sh=int(q['shown_ns']); su=int(q['submit_ns'])
        if sh==0: k['zero']+=1
        if sh==2**64-1: k['never']+=1
        if sh==2**64-2: k['unchanged']+=1; continue
        g=(su-was)/1e6 if was else -1; was=su
        n='rest' if 2000<=g<=4000 else '0.3s' if 200<=g<=400 else '60ms' if 0<=g<=100 else 'other %.0f'%g
        a=c.setdefault(n,[0,0]); a[0]+=1; a[1]+= sh>=2**63 or sh<su
    print(f,len(r),'frames',k,{n:'%d, %d without a time'%tuple(v) for n,v in c.items()})
