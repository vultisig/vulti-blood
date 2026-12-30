from pathlib import Path
import sys, re, hashlib, json, os, subprocess
root,out=map(Path,sys.argv[1:])
here=Path(__file__).resolve().parent
tls=root/'blood/net/tls'
rev="f3fc22cb0beab5bef698feaf274a7d472deb61af"
repo=Path(os.environ.get("BLOOD_SRC") or sys.exit("Set BLOOD_SRC to a clone of github.com/anomalyco/blood with the pinned commits"))
def decl(src,name):
    lines=src.decode().split('\n')
    i,=[i for i,line in enumerate(lines) if re.match(r'^(?:(?:priv|pub) )?(?:linear )?(?:fn|enum|struct|const) '+re.escape(name)+r'(?![.\w])',line)]
    j=lines.index('}',i) if lines[i].endswith('{') else i
    while i and lines[i-1].startswith('@'): i-=1
    return '\n'.join(lines[i:j+1])
def sha(b): return hashlib.sha256(b).hexdigest()
parts=['namespace vproof']
pins={}
import shutil
parts += ['priv struct Flight { id: u64 }','priv struct HelloPlan { id: u64 }','priv struct HelloSent { id: u64 }']
for file,names in [('types','Phase SigScheme Rule RuleBroken HandshakeState'),('handshake','Leaf HS_MAX_IDLE HS_ENCRYPTED_EXTENSIONS HS_CERTIFICATE HS_CERTIFICATE_REQUEST HS_CERTIFICATE_VERIFY HS_FINISHED hs_once'),('handshake/client','hs_idle'),('handshake/wire','HsWait hs_phase hs_waiting hs_takes hs_verified hs_flight_message hs_flight_messages hs_on_certificate_request')]:
    path=file+'.blood'
    local=(tls/path).read_bytes()
    original=subprocess.check_output(['git','-C',str(repo),'show',rev+':pkg/tls/'+path])
    hashes={}
    for name in names.split():
        s=decl(local,name)
        if s!=decl(original,name): sys.exit('changed '+name)
        hashes[name]=sha(s.encode())
        if name in ('hs_flight_message','hs_flight_messages','hs_on_certificate_request'): continue
        if name=='HandshakeState': s=s.replace('linear enum','enum')
        if name=='Leaf': s=s.replace('key_buf: Vec<u8>', 'key_buf: u64').replace('key: PublicKey','key: u64')
        parts.append(s)
    pins[path]=dict(local=sha(local),original=sha(original),matched=hashes)
if json.loads((here/'pins.json').read_text()) != dict(revision=rev,files=pins):
    sys.exit('TLS source digest mismatch')
wire=(tls/'handshake/wire.blood').read_bytes()
batch=decl(wire,'hs_flight_messages')
coalesced,=[line.strip().split('wait = ')[1] for line in batch.splitlines() if 'wait = HsWait.Finished' in line]
parts.append('priv fn joined_verify(buf: u64, raw_key: u64, not_after: i64, chain_len: u8, scheme: SigScheme) -> HsWait { '+coalesced.replace('key_buf: []','key_buf: 0')+' }')
parts.append((here/'adapter.blood').read_text())
dst=out/'apps/vproof'
for folder in ('specs','proofs'): (dst/folder).mkdir(parents=True,exist_ok=True)
for path in ('package.blood','specs/state_spec.blood','proofs/state.proof'):
    shutil.copyfile(here/Path(path).name,dst/path)
(dst/'body.blood').write_text('\n'.join(parts)+'\n')
