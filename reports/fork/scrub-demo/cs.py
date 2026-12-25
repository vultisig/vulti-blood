import sys,json,subprocess,random,collections,hashlib,os
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives import serialization as Z
N=0xffffffffffffffffffffffffffffffffffffffffffffffffc7634d81f4372ddf581a0db248b0a77aecec196accc52973
exe,d=sys.argv[1:3]; os.makedirs(d,exist_ok=True)
pub=lambda x:ec.derive_private_key(x,ec.SECP384R1()).public_key().public_bytes(Z.Encoding.DER,Z.PublicFormat.SubjectPublicKeyInfo).hex().upper()
seen=collections.defaultdict(list);H=hashlib.sha256()
for seed in range(10):
    g=random.Random(seed); x=g.randrange(1,N); w=g.randrange(1,N)
    s={"id":1,"secret":"%096X"%x,"public":{"epoch":0,"threshold":2,"group_public":pub(g.randrange(1,N)),"verification_shares":{"1":pub(x),"2":pub(g.randrange(1,N))}}}
    a=f'{d}/{seed}.json';b=f'{d}/{seed}.rnd';o=f'{d}/{seed}.out';nd=f'{d}/{seed}.nd'
    open(a,'w').write(json.dumps(s,separators=(',',':')));open(b,'wb').write(w.to_bytes(48,'big')+bytes(g.randrange(256) for _ in range(48)))
    subprocess.run([exe,a,b,o],check=True); t=open(o,'rb').read();H.update(t);p=json.loads(t)
    assert p['r']==pub(w),'R is not w G'
    cx=(int(p['s'],16)-w)%N
    with open(nd,'w') as f:
        for n,k in (('nonce',w),('key_share',x),('challenge*share',cx)):
            m=(k<<384)%N
            f.write(f"{n},bytes {k.to_bytes(48,'big').hex()}\n{n},limbs {k.to_bytes(48,'little').hex()}\n{n},Montgomery {m.to_bytes(48,'little').hex()}\n")
        f.write(f"key_share,hex_text {('%096X'%x).encode().hex()}\n")
    q=subprocess.run([exe,a,b,nd],capture_output=True,text=True); assert q.returncode==0,q.stdout
    for l in q.stdout.splitlines(): n,*r=l.split(); seen[n].append([int(i) for i in r])
rg=lambda v:str(min(v)) if min(v)==max(v) else f'{min(v)}-{max(v)}'
for n,r in seen.items():
    print(f"  {n:28} "+' / '.join(rg([q[i] for q in r]) for i in range(3)))
print('  outputs #'+H.hexdigest()[:16])
