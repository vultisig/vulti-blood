# cs2.py cases DIR            write 10 sets of inputs (once)
# cs2.py residue DIR RUN      check every answer against this file's own arithmetic, then count what is left
import sys,json,subprocess,random,collections,hashlib,hmac,os
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives import serialization as Z
from cryptography.hazmat.primitives.ciphers.aead import ChaCha20Poly1305
N3=0xffffffffffffffffffffffffffffffffffffffffffffffffc7634d81f4372ddf581a0db248b0a77aecec196accc52973
N2=0xffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551
P2=2**256-2**224+2**192+2**96-1
R=lambda x,c:ec.derive_private_key(x,c)
der=lambda x:R(x,ec.SECP384R1()).public_key().public_bytes(Z.Encoding.DER,Z.PublicFormat.SubjectPublicKeyInfo).hex().upper()
sec1=lambda x:R(x,ec.SECP256R1()).public_key().public_bytes(Z.Encoding.X962,Z.PublicFormat.CompressedPoint)
J=lambda v:json.dumps(v,separators=(',',':')).encode()
H3=lambda x:'%096X'%x
H2=lambda x:'%064X'%x
def h2s(h,n,tag,parts):
    d=h();[d.update(len(p).to_bytes(4,'big')+p) for p in (tag,*parts)];return int.from_bytes(d.digest(),'big')%n
def case(n):
    g=random.Random(1000+n);s=lambda m:g.randrange(1,m)
    x0,a,k0,b=s(N3),s(N3),s(N2),s(N2);X=lambda i:(x0+a*i)%N3;K=lambda i:(k0+b*i)%N2
    seed=g.randbytes(32);mx=h2s(hashlib.sha384,N3,b'vulti/cosign-mask/x/v1',[seed,b'\6']);mk=h2s(hashlib.sha256,N2,b'vulti/cosign-mask/k/v1',[seed,b'\6'])
    vs={str(i):der(X(i)) for i in(1,2,3)};pub={"epoch":0,"threshold":2,"group_public":der(x0),"verification_shares":vs}
    part=lambda i,l,sg:{"from":i,"epoch":0,"x":H3((l*X(i)+sg*mx)%N3),"k":H2((l*K(i)+sg*mk)%N2)}
    dev=s(N2);e=g.randrange(1,1<<255);w=e<<128|g.getrandbits(128)
    return dict(X=X,K=K,mx=mx,mk=mk,seed=seed,pub=pub,p1=part(1,-4,1),p2=part(2,5,-1),dev=dev,e=e,w=w)
def agreed(c):
    k=R(c['e'],ec.SECP256R1());q=(k.exchange(ec.ECDH(),R(c['dev'],ec.SECP256R1()).public_key()));return q
def shared(c):
    q=R(c['e']*c['dev']%N2,ec.SECP256R1()).public_key().public_numbers();return q.x,q.y
def secret_key(c):
    x,y=shared(c);sh=bytes([2|y&1])+x.to_bytes(32,'big')
    prk=hmac.new(bytes(32),sh+sec1(c['e'])+sec1(c['dev']),hashlib.sha256).digest();return prk,hmac.new(prk,b'vulti/seal/v1\1',hashlib.sha256).digest()
def sealed(c): return sec1(c['e'])+ChaCha20Poly1305(secret_key(c)[1]).encrypt(bytes(12),J(c['p1']),b'vulti/cosign-part/v1')
def forms(v,n,name,x):
    b=48 if n==N3 else 32
    for f,q in(('bytes',x.to_bytes(b,'big')),('limbs',x.to_bytes(b,'little')),('Montgomery',((x<<8*b)%n).to_bytes(b,'little'))):v.append((name+','+f,q))
def text(v,name,s): v.append((name+',hex_text',s.encode()))
def needles(o,c):
    v=[]
    if o in'eh':
        i,l,p,sg=(1,-4,c['p1'],1) if o=='e' else (2,5,c['p2'],-1)
        forms(v,N3,'key_share',c['X'](i));forms(v,N2,'share_of_k',c['K'](i));text(v,'key_share',H3(c['X'](i)));text(v,'share_of_k',H2(c['K'](i)))
        for n,nm,m,t,q in((N3,'x',c['mx'],l*c['X'](i)%N3,p['x']),(N2,'k',c['mk'],l*c['K'](i)%N2,p['k'])):
            forms(v,n,'mask_of_'+nm,m);forms(v,n,'minus_mask_of_'+nm,-m%n);forms(v,n,'Lagrange*share_'+nm,t);forms(v,n,nm+'_of_the_part',int(q,16));text(v,nm+'_of_the_part',q)
        v.append(('seed',c['seed']))
    elif o=='f':
        forms(v,N3,'new_share',c['X'](6));forms(v,N2,'its_share_of_k',c['K'](6));text(v,'new_share',H3(c['X'](6)));text(v,'its_share_of_k',H2(c['K'](6)))
        for nm,p in(('first',c['p1']),('second',c['p2'])):
            forms(v,N3,'x_of_the_%s_part'%nm,int(p['x'],16));forms(v,N2,'k_of_the_%s_part'%nm,int(p['k'],16));text(v,'x_of_the_%s_part'%nm,p['x']);text(v,'k_of_the_%s_part'%nm,p['k'])
    elif o in'so':
        p=c['p1'];forms(v,N3,'x_of_the_part',int(p['x'],16));forms(v,N2,'k_of_the_part',int(p['k'],16));v.append(('text_of_the_part',J(p)));text(v,'x_of_the_part',p['x']);text(v,'k_of_the_part',p['k'])
        if o=='s':forms(v,N2,'ephemeral_scalar',c['e'])
        x,y=shared(c);forms(v,P2,'agreed_x',x);forms(v,P2,'agreed_y',y);prk,key=secret_key(c);v+=[('HKDF_prk',prk),('cipher_key',key)]
    else:
        forms(v,N3,'key_share',c['X'](1));text(v,'key_share',H3(c['X'](1)));forms(v,N3,'nonce',c['w']);forms(v,N3,'challenge*share',(c['s']-c['w'])%N3)
    return v
def right(o,c,t):
    if o=='e':return t==J(c['p1'])
    if o=='h':return t==J(c['p2'])
    if o=='o':return t==J(c['p1'])
    if o=='s':return t==sealed(c)
    j=json.loads(t)
    if o=='f':return j['id']==6 and j['secret']==H3(c['X'](6)) and j['pq']==H2(c['K'](6)) and j['public']['cosigners']=={'6':der(c['X'](6))}
    c['s']=int(j['s'],16);return j['r']==der(c['w'])
OPS=[('e','enroll_part'),('h','enroll_part, higher id'),('f','enroll_finish'),('s','seal_part'),('o','open_part'),('p','prove_holds')]
if sys.argv[1]=='cases':
    for n in range(10):
        c=case(n);d=f'{sys.argv[2]}/{n}';os.makedirs(d,exist_ok=True);sh=lambda i:J({"id":i,"secret":H3(c['X'](i)),"public":c['pub'],"pq":H2(c['K'](i))})
        x,_=shared(c);assert x.to_bytes(32,'big')==agreed(c)
        for f,b in dict(share=sh(1),other=sh(2),part1=J(c['p1']),public=J(c['pub']),parts=J([c['p1'],c['p2']]),key=sec1(c['dev']),seed=c['seed'],random=c['w'].to_bytes(48,'big'),sealed=sealed(c),agreed=x.to_bytes(32,'big')).items():open(f'{d}/{f}','wb').write(b)
    sys.exit()
rg=lambda v:str(min(v)) if min(v)==max(v) else f'{min(v)}-{max(v)}'
ds,exe=sys.argv[2:4];H=hashlib.sha256();ok=0;left=0
for o,name in OPS:
    seen=collections.OrderedDict()
    for n in range(10):
        c=case(n);d=f'{ds}/{n}';t=f'{exe}.{o}';q=subprocess.run([exe,d,o,'out',t],capture_output=True,text=True);assert q.returncode==0,(name,q.stdout)
        a=open(t,'rb').read();assert right(o,c,a),(name,n,'wrong answer');ok+=1;H.update(a)
        nd=needles(o,c);open(t,'w').write(''.join(f'{k} {b.hex()}\n' for k,b in nd))
        q=subprocess.run([exe,d,o,'find',t],capture_output=True,text=True);assert q.returncode==0,(name,q.stdout)
        rows=q.stdout.splitlines();assert len(rows)==len(nd)
        for l in rows:k,*r=l.split();seen.setdefault(k,[]).append([int(i) for i in r])
    os.remove(t);hit=[(k,r) for k,r in seen.items() if any(i[2] for i in r)]
    print(f'{name}: {len(hit)} of {len(seen)} forms found');left+=len(hit)
    for k,r in hit:print(f"  {k:36} "+' / '.join(rg([i[j] for i in r]) for j in range(3)))
print(f'answers right {ok} of 60, outputs #{H.hexdigest()[:16]}, forms left {left}')
