# compare.py : every state, both themes, both sizes: pixels, and element by element (frames from the trees, ink from the pictures)
import os,subprocess,re,sys,collections
E='SCRATCH/mac3/e85'; R='DEV/Vulti/vulti-blood/reports/handoff/mac/ui/reference'
px=subprocess.Popen([E+'/pixc3'],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True)
def ask(*a): px.stdin.write('\t'.join(str(x) for x in a)+'\n'); px.stdin.flush(); return px.stdout.readline().rstrip('\n')
def tree(f):
    o=[]
    for l in open(f).read().split('\n')[1:]:
        c=l.split('\t')
        if len(c)>=8: o.append(dict(d=int(c[0]),role=c[1],sub=c[2],t=c[3],x=float(c[4]),y=float(c[5]),w=float(c[6]),h=float(c[7])))
    return o
def seg(f,x,y,w,h,gap=5):
    r=ask('seg',f,f'{x:.1f}',f'{y:.1f}',f'{w:.1f}',f'{h:.1f}',gap)
    if r=='-': return None,[]
    p=r.split(' | '); return p[0].split()[1],[(*map(float,s.split()[:4]),s.split()[4]) for s in p[1:]]
def rgb(h): return [int(h[i:i+2],16) for i in (1,3,5)]
def cd(a,b): return max(abs(p-q) for p,q in zip(rgb(a),rgb(b)))
SKIP={'software key'}; ALIAS={'show / filter':'show'}
def norm(t): t=re.sub(r'\s+',' ',t).strip().lower(); t=re.sub(r'version [\d.]+','version',t); t=re.sub(r' / [01]$','',t); t=re.sub(r'^[\d.]+ \(1\)$','version number',t); t=re.sub(r'^\d+ seconds left','seconds left',t); t=re.sub(r'^\d{3} \d{3}$','the code',t); return ALIAS.get(t,t)
def elements(T,swift,W,H,sheet=False):
    """The things of a screen: kind, words, frame."""
    o=[]; g=[e for e in T if e['role']=='AXGroup' and e['w']>200]
    for i,e in enumerate(T):
        r,t=e['role'],e['t']
        if e['w']<=0 or e['h']<=0 or t in SKIP: continue
        if r in('AXStaticText','AXHeading') and t: o.append(('text',t,e))
        elif r in('AXButton','AXMenuButton') and t and not e['sub'].startswith('AXIncre') and not e['sub'].startswith('AXDecre'): o.append(('button',t,e))
        elif r=='AXPopUpButton':
            if not swift and ', ' in t: o.append(('text',t.split(', ')[0],dict(e,x=30.0 if sheet else 108.0,y=e['y']+e['h']/2-10,w=150.0,h=20.0,made=1)))
            o.append(('popup',t.split(', ')[-1],e))
        elif r=='AXTextField':
            if swift:
                lab=[x for x in T[:i] if x['role']=='AXStaticText' and abs(x['y']-e['y'])<4 and x['x']<e['x']]; n=lab[-1]['t'] if lab else (t.split(' / ')[0] if ' / ' in t else 'Search' if e['w']>=290 and e['y']<10 or e['sub']=='AXSearchField' else t if t and not e['sub'] else 'field')
            else:
                n=t.split(' / ')[0]
                if sheet:
                    mid=e['y']+(e['h']/2 if e['h']<40 else 17); wide=e['x']<50
                    o.append(('text',n,dict(e,x=30.0,y=mid-10,w=205.0 if wide else max(e['x']-34.0,20.0),h=20.0,made=1)))
                    if wide: e=dict(e,x=240.0,w=e['x']+e['w']-240.0)
            o.append(('field',n,e))
        elif r=='AXCheckBox':
            if swift:
                lab=[x for x in T if x['role']=='AXStaticText' and abs(x['y']+x['h']/2-e['y']-e['h']/2)<16 and x['x']<e['x']]; n=min(lab,key=lambda x:abs(x['y']+x['h']/2-e['y']-e['h']/2))['t'] if lab else 'switch'
            else: n=re.split(r' / |, ',t)[0]; o.append(('text',n,dict(e,w=e['w']-60,made=1)))
            o.append(('switch',n,e))
        elif r in('AXRadioButton',) and t: o.append(('segment',t,e))
    return o
def match(a,b):
    """Swift with Blood by kind and words; a long text by its beginning."""
    used=set(); pairs=[]; miss=[]
    for x in a:
        best=None
        for j,y in enumerate(b):
            if j in used: continue
            p,q=norm(x[1]),norm(y[1])
            ok=p==q or (min(len(p),len(q))>14 and p[:26]==q[:26]) or (x[0]=='button' and y[0]=='button' and len(q)>3 and (p.startswith(q+',') or q.startswith(p+',')))
            if not ok: continue
            if x[0]!=y[0] and not ({x[0],y[0]}<={'popup','button','text'} and not {x[0],y[0]}<={'segment','button'}): continue
            s=0 if x[0]==y[0] else 1
            if best is None or s<best[0]: best=(s,j)
        if best: used.add(best[1]); pairs.append((x,b[best[1]]))
        else: miss.append(x)
    left=[y for j,y in enumerate(b) if j not in used]; m2=[]
    for x in miss:   # the same kind of thing with other words, in nearly the same place
        c=[y for y in left if y[0]==x[0] and x[0] in('field','switch') and 'made' not in y[2] and abs(y[2]['y']+y[2]['h']/2-x[2]['y']-x[2]['h']/2)<30]
        if c: y=min(c,key=lambda y:abs(y[2]['y']+y[2]['h']/2-x[2]['y']-x[2]['h']/2)); left.remove(y); pairs.append(((x[0],y[1],x[2]),y))
        else: m2.append(x)
    return pairs,m2,left
rows=[]; states=[]
def put(st,th,el,prop,s,b,d):
    if th=='dark' and 'colour' not in prop: return   # places are the same in the dark: written once, under light
    rows.append((st,th,el,prop,s,b,d))
def num(st,th,el,prop,s,b,least=1.0):
    d=b-s
    if abs(d)>=least: put(st,th,el,prop,f'{s:.1f}',f'{b:.1f}',f'{d:+.1f}')
def bounds(p): 
    if not p: return None
    x=min(q[0] for q in p); y=min(q[1] for q in p); return x,y,max(q[0]+q[2] for q in p)-x,max(q[1]+q[3] for q in p)-y
def one(st,th,sfx):
    sf=f'{R}/{st}-{th}{sfx}.png'; bf=f'{E}/shots/{st}-{th}{sfx}.png'; W=460 if sfx else 900
    A=tree(f'{R}/frames/{st}{sfx}.tsv'); B=tree(f'{E}/tree/{st}{sfx}.tsv')
    root=A[0]; sheet=root['role']!='AXWindow'; H=root['h']; WW=root['w']; ox=oy=0
    name=st+('-small' if sfx else '')
    if sheet:
        c=[e for e in B if e['role'] in('AXGroup','AXSheet') and e['d']>=1 and e['w']>=min(230,W-60) and e['h']>=80 and e['w']<W-1]
        if not c: put(name,th,'sheet','shown','yes','no','missing'); states.append((name,th,'sheet not found',0,0,0)); return
        s=c[0]; ox,oy=s['x'],s['y']
        num(name,th,'sheet','width',WW,s['w'],.5); num(name,th,'sheet','height',H,s['h'],.5)
        BH=s['h']; BW=s['w']
    else: BH=B[0]['h']; BW=B[0]['w']
    n0=len(rows)
    d=ask('diff',sf,bf,0,0,ox,oy,WW,H,f'{E}/diff/{name}-{th}.png')
    B=[dict(e,x=e['x']-ox,y=e['y']-oy) for e in B if not sheet or (e['d']>s['d'])]
    a=elements(A,True,WW,H); b=elements(B,False,BW,BH,sheet); pairs,miss,extra=match(a,b)
    seen=lambda e:0<=e['y']+e['h']/2<=(H if not sheet else H)
    for k,t,e in miss: seen(e) and put(name,th,f'{k} "{t[:60]}"','present',f'yes, at {e["x"]:.1f} {e["y"]:.1f}, {e["w"]:.1f} x {e["h"]:.1f}','no','missing in Blood')
    for k,t,e in extra: seen(e) and 'made' not in e and not(e['y']<30 and k=='text') and put(name,th,f'{k} "{t[:60]}"','present','no',f'yes, at {e["x"]:.1f} {e["y"]:.1f}, {e["w"]:.1f} x {e["h"]:.1f}','extra in Blood')
    worst=0
    top=0 if not sheet else 48; low=H if not sheet else H-1
    if sheet and any(e['role']=='AXScrollArea' for e in A): sc=[e for e in A if e['role']=='AXScrollArea'][0]; top,low=sc['y'],sc['y']+sc['h']
    for (k,t,e),(k2,t2,f) in pairs:
        def out(q): return q['y']<-2 or q['y']+q['h']>H+1 or (sheet and k!='button' and (q['y']<0 or q['y']+q['h']>H))
        if out(e) or out(f):
            if out(e)!=out(f): num(name,th,f'{k} "{t[:60]}"','y (one of the two is out of sight)',e['y'],f['y'])
            continue
        el=f'{k} "{t[:60]}"'
        if k!=k2: put(name,th,el,'kind',k,k2,'other kind')
        inset=0 if ',' in t else 8 if e['h']>=36 and k in('button','popup') and e['y']<20 else 2.5 if k in('button','popup','segment') and e['h']>=20 else 0
        ga,pa=seg(sf,e['x']+inset,e['y']+inset,e['w']-2*inset,e['h']-2*inset)
        # a Blood text is as wide as its box: its ink says where it is
        i2=0 if ',' in t2 and k2=='button' else 2.5 if k2 in('button','popup','segment','field') and f['h']>=20 and 'made' not in f else 0
        gb,pb=seg(bf,f['x']+ox+i2,f['y']+oy+i2,f['w']-2*i2,f['h']-2*i2)
        pb=[(p[0]-ox,p[1]-oy,*p[2:]) for p in pb]
        if k=='switch': pb=pb[-1:] if pb else pb
        if k in('field','popup','segment') or (k=='button' and e['h']>=20): num(name,th,el,'accessibility frame, height',e['h'],f['h']); num(name,th,el,'accessibility frame, middle y',e['y']+e['h']/2,f['y']+f['h']/2)
        if k in('popup','segment') : num(name,th,el,'accessibility frame, width',e['w'],f['w'])
        u,v=bounds(pa),bounds(pb)
        if u and v:
            if len(pa)==len(pb)>1:
                for n,(m,o) in enumerate(zip(pa,pb)):
                    for i,q in enumerate(('x','y','width','height')): num(name,th,el,f'piece {n+1} of {len(pa)}, {q}',m[i],o[i])
            else:
              for i,q in enumerate(('ink x','ink y','ink width','ink height')): num(name,th,el,q,u[i],v[i])
              num(name,th,el,'ink right edge',u[0]+u[2],v[0]+v[2])
            worst=max(worst,abs(u[0]-v[0]),abs(u[1]-v[1]))
            if len(pa)!=len(pb): sh=lambda P:'; '.join(f'{q[0]:.1f},{q[1]:.1f} {q[2]:.1f}x{q[3]:.1f}' for q in P[:6]); put(name,th,el,'pieces drawn (x,y wxh each)',sh(pa),sh(pb),f'{len(pb)-len(pa):+d}')
            ca=max(pa,key=lambda p:p[2]*p[3])[4]; cb=max(pb,key=lambda p:p[2]*p[3])[4]
            if cd(ca,cb)>=8: put(name,th,el,'ink colour',ca,cb,str(cd(ca,cb)))
        elif u and not v: put(name,th,el,'ink','drawn','nothing drawn','no ink')
        elif v and not u: put(name,th,el,'ink','nothing drawn','drawn','extra ink')
        if ga and gb and cd(ga,gb)>=4: put(name,th,el,'ground colour',ga,gb,str(cd(ga,gb)))
    if th=='light':
        for bx,edge in ((30 if False else (24 if sheet else (102 if W==900 else 24)),'boxes'),):
            def boxes(fn,x,y,h):
                r=ask('run',fn,'v',x,y,h).split(); o=[]; 
                q=[(float(a.split('-')[0]),float(a.split('-')[1]),c) for a,c in zip(r[0::2],r[1::2])]
                for a,b,c in q:
                    if b<=50 or cd(c,'#FFF8F5')<4: continue
                    a=max(a,50.0)
                    if o and a-o[-1][1]<=.6: o[-1]=(o[-1][0],b,o[-1][2])
                    else: o.append((a,b,c))
                return [(a,b-a,c) for a,b,c in o if b-a>=14],''
            u,g1=boxes(sf,bx,0,H); v,g2=boxes(bf,bx+ox,oy,H)
            if len(u)==len(v):
                for i,(m,n) in enumerate(zip(u,v)): num(name,th,f'box {i+1} of {len(u)} down the page','top',m[0],n[0]); num(name,th,f'box {i+1} of {len(u)} down the page','height',m[1],n[1]); (cd(m[2],n[2])>=4 and put(name,th,f'box {i+1} of {len(u)} down the page','ground colour',m[2],n[2],str(cd(m[2],n[2]))))
            else: put(name,th,'boxes down the page','top and height, points',' '.join(f'{a:.1f}+{b:.1f}' for a,b,c in u),' '.join(f'{a:.1f}+{b:.1f}' for a,b,c in v),f'{len(v)-len(u):+d} boxes')
    for what,(x,y,w,h) in (('sheet title',(28,8,340,34)),) if sheet else (('page title',(140,12,260 if W==900 else 90,26)),) if any(e['role']=='AXToolbar' for e in A) else ():
        ga,pa=seg(sf,x,y,w,h,9); gb,pb=seg(bf,x+ox,y+oy,w,h,9); pa=[q for q in pa if q[3]>6]; pb=[(q[0]-ox,q[1]-oy,*q[2:]) for q in pb if q[3]>6]
        if pa and pb:
            for i,q in enumerate(('ink x','ink y','ink width','ink height')): num(name,th,what,q,pa[0][i],pb[0][i],.5)
            if cd(pa[0][4],pb[0][4])>=8: put(name,th,what,'ink colour',pa[0][4],pb[0][4],str(cd(pa[0][4],pb[0][4])))
        elif pa or pb: put(name,th,what,'ink','drawn' if pa else 'none','drawn' if pb else 'none','')
    p=d.split(); states.append((name,th,p[3] if len(p)>5 else d,p[5] if len(p)>5 else '',len(rows)-n0,f'{worst:.1f}'))
if __name__=='__main__':
    os.makedirs(E+'/diff',exist_ok=True); only=sys.argv[1:]
    names=sorted({f[:-4] for f in os.listdir(R+'/frames') if f.endswith('.tsv')})
    for n in names:
        sfx='-small' if n.endswith('-small') else ''; st=n[:-6] if sfx else n
        if only and st not in only: continue
        for th in('light','dark'):
            if not os.path.exists(f'{E}/shots/{st}-{th}{sfx}.png') or not os.path.exists(f'{E}/tree/{st}{sfx}.tsv'): states.append((n,th,'no Blood picture','','','')); continue
            one(st,th,sfx)
    out=E+('/try' if only else ''); open(out+'/differences.tsv' if not only else E+'/log/diff-try.tsv','w').write('state\ttheme\telement\tproperty\tswift\tblood\tdelta\n'+''.join('\t'.join(r)+'\n' for r in rows))
    open(E+('/states.tsv' if not only else '/log/states-try.tsv'),'w').write('state\ttheme\tpixels differ %\tstrongly differ %\tdifferences\tworst shift pt\n'+''.join('\t'.join(map(str,r))+'\n' for r in states))
