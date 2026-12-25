import random,hmac,hashlib,sys,subprocess
P=2**256-2**224+2**192+2**96-1;N=0xffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551
G=(0x6b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296,0x4fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5)
def add(a,b):
    if a is None:return b
    if b is None:return a
    if a[0]==b[0]:
        if (a[1]+b[1])%P==0:return None
        l=(3*a[0]**2-3)*pow(2*a[1],-1,P)
    else:l=(b[1]-a[1])*pow(b[0]-a[0],-1,P)
    x=(l*l-a[0]-b[0])%P;return x,(l*(a[0]-x)-a[1])%P
def mul(k,p):
    r=None
    while k:
        if k&1:r=add(r,p)
        p=add(p,p);k>>=1
    return r
enc=lambda p:bytes([2|p[1]&1])+p[0].to_bytes(32,'big')
R=random.Random(20261225);sc=lambda:R.getrandbits(255)%N
nd=[]
def forms(op,name,v,m):
    nd.append((f"{op}/{name},bytes",v.to_bytes(32,'big')));nd.append((f"{op}/{name},limbs",v.to_bytes(32,'little')));nd.append((f"{op}/{name},Montgomery",((v<<256)%m).to_bytes(32,'little')))
def wr(f,l): open(f,'w').write(''.join(f"{n} {b.hex()}\n" for n,b in l))
D=sys.argv[1];exe=sys.argv[3]
if sys.argv[2]=='seal':
    sk,k,c2=sc(),sc(),sc();pk=mul(sk,G);sh=mul(k,pk)
    random_=k.to_bytes(32,'big')+c2.to_bytes(32,'big')
    share=lambda i:(sk+k*i)%N
    base=[("pk",enc(pk)),("sk",sk.to_bytes(32,'big')),("aad",b"vulti/share/v1"),("plain",R.randbytes(200)),("random",random_),("shared",enc(sh)),("x",sh[0].to_bytes(32,'big')),("members",bytes([1,2,3])),("participants",bytes([1,3])),("parts",share(1).to_bytes(32,'big')+share(2).to_bytes(32,'big')),("shares",b''.join(bytes([i])+share(i).to_bytes(32,'big') for i in(1,2)))]
    wr(D+'/case',base);wr(D+'/needles',[]);subprocess.run([exe,D+'/case',D+'/needles','seal',D+'/o'],check=True)
    sealed=open(D+'/o','rb').read();assert sealed[:33]==enc(mul(k,G))
    wr(D+'/case',base+[("sealed",sealed)])
    prk=hmac.new(bytes(32),enc(sh)+sealed[:33]+enc(pk),hashlib.sha256).digest();key=hmac.new(prk,b"vulti/seal/v1\x01",hashlib.sha256).digest()
    forms("seal","ephemeral_scalar",k,N)
    for o in("open_secret","public_of_secret"):forms(o,"private_scalar",sk,N)
    forms("random_scalar","drawn_scalar",k,N);forms("deal","k",sk,N);forms("deal","coefficient",k,N)
    w=sk*3*pow(2,-1,N)%N;forms("reshare_part","k_me",sk,N);forms("reshare_part","weighted",w,N);forms("reshare_part","coefficient",k,N)
    forms("sum","a_part",share(1),N);forms("sum","the_sum",(share(1)+share(2))%N,N);forms("interpolate","a_share",share(1),N);forms("interpolate","k",sk,N)
    for o in("seal","open_secret","open_x","open_shared"):
        forms(o,"shared_x",sh[0],P);forms(o,"shared_y",sh[1],P);nd.append((o+"/cipher_key",key));nd.append((o+"/HKDF_prk",prk))
else:
    d=sc();h=bytes([7]*32)
    js='{"rp_id":"example.com","credential_id":"%s","user_handle":"%s","user_name":"jo","private_key":"%s","created_at":7}'%(R.randbytes(16).hex(),R.randbytes(6).hex(),d.to_bytes(32,'big').hex())
    wr(D+'/case',[("json",js.encode()),("hash",h)]);wr(D+'/needles',[]);subprocess.run([exe,D+'/case',D+'/needles','assert',D+'/o'],check=True)
    o=open(D+'/o','rb').read()[1:];parts=[]
    while o:
        n=int.from_bytes(o[:4],'little');parts.append(o[4:4+n]);o=o[4+n:]
    s=parts[3];rl=s[3];r=int.from_bytes(s[4:4+rl],'big');ss=int.from_bytes(s[6+rl:],'big')
    z=int.from_bytes(hashlib.sha256(parts[2]+h).digest(),'big');k=(z+r*d)*pow(ss,-1,N)%N
    if mul(k,G)[0]%N!=r: sys.exit("nonce not recovered")
    forms("assert","key",d,N);nd.append(("assert/key,hex",d.to_bytes(32,'big').hex().encode()));forms("assert","nonce",k,N);forms("assert","nonce_inverse",pow(k,-1,N),N)
wr(D+'/needles',nd)
