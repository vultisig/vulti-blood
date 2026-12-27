"""measures.tsv from the frames files: one line per state and size. Points, from the accessibility frames; nothing guessed."""
import csv,glob,os,collections,sys
D='SCRATCH/mac3/e12/tree'
out=[['state','size','window','column x','column width','inset left','inset right','first box top','box heights','full-width row heights (count)','text line pitch inside boxes (count)','gap box to box','header height','gap box to header','gap header to box','side bar']]
def f(x): return ('%.1f'%x).rstrip('0').rstrip('.')
def cnt(l): return ', '.join(f'{f(k)} ({n})' for k,n in sorted(collections.Counter(round(x*2)/2 for x in l).items(),key=lambda t:-t[1])[:6]) or '-'
for d in sorted(glob.glob(D+'/w*-light-*'))+[D+'/setup-ld',D+'/setup-ls']:
    size={'setup-ld':'default','setup-ls':'small'}.get(os.path.basename(d)) or d.rsplit('-',1)[1]
    for p in sorted(glob.glob(d+'/*.tsv')):
        R=[r for r in csv.DictReader(open(p),delimiter='\t',quoting=csv.QUOTE_NONE)]
        for r in R:
            for k in 'xywh': r[k]=float(r[k])
            r['depth']=int(r['depth'])
        W=R[0]; st=os.path.basename(p)[:-4]
        i=next((i for i,r in enumerate(R) if r['role']=='AXScrollArea'),None)
        if i is None: out.append([st,size,f"{f(W['w'])}x{f(W['h'])}"]+['-']*12+['none']); continue
        sd=R[i]['depth']; S=[]
        for r in R[i+1:]:
            if r['depth']<=sd: break
            S.append(r)
        boxes=[r for r in S if r['depth']==sd+1 and r['role']=='AXGroup' and r['w']>200 and r['h']>10]
        heads=[r for r in S if r['depth']==sd+1 and r['role'] in('AXStaticText','AXHeading') and r['h']>5]
        if not boxes: out.append([st,size,f"{f(W['w'])}x{f(W['h'])}"]+['-']*12+['none']); continue
        x=min(b['x'] for b in boxes); w=max(b['w'] for b in boxes)
        rows=[r['h'] for r in S if r['role']=='AXButton' and r['w']>=w-2]
        pitch=[]
        for b in boxes:
            ys=sorted({r['y'] for r in S if r['role']=='AXStaticText' and r['depth']>sd+1 and b['y']<=r['y']<b['y']+b['h'] and r['x']<b['x']+30})
            pitch+=[q-p_ for p_,q in zip(ys,ys[1:])]
        gg=[];bh=[];hb=[]
        flow=sorted(boxes+heads,key=lambda r:r['y'])
        for a,b in zip(flow,flow[1:]):
            g=b['y']-a['y']-a['h']; A=a in boxes; B=b in boxes
            (gg if A and B else bh if A else hb if B else []).append(g)
        out.append([st,size,f"{f(W['w'])}x{f(W['h'])}",f(x),f(w),f(x),f(W['w']-x-w),f(boxes[0]['y']),cnt([b['h'] for b in boxes]),cnt(rows),cnt(pitch),cnt(gg),cnt([h['h'] for h in heads]),cnt(bh),cnt(hb),'none'])
csv.writer(open(sys.argv[1],'w'),delimiter='\t',lineterminator='\n',quoting=csv.QUOTE_NONE,quotechar=None,escapechar='\\').writerows(out); print(len(out)-1,'lines')
