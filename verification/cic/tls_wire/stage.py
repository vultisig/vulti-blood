from pathlib import Path
import sys, re, hashlib, json, os, subprocess
root,out=map(Path,sys.argv[1:])
here=Path(__file__).resolve().parent
tls=root/'blood/net/tls'
rev="f3fc22cb0beab5bef698feaf274a7d472deb61af"
repo=Path(os.environ.get("BLOOD_SRC", Path.home()/"Dev/Vulti/blood-fork"))
def decl(src,name):
    lines=src.decode().split('\n')
    i,=[i for i,line in enumerate(lines) if re.match(r'^(?:(?:priv|pub) )?(?:fn|enum|struct|const) '+re.escape(name)+r'(?![.\w])',line)]
    j=lines.index('}',i) if lines[i].endswith('{') else i
    while i and lines[i-1].startswith('@'): i-=1
    return '\n'.join(lines[i:j+1])
def sha(b): return hashlib.sha256(b).hexdigest()
parts=['namespace vproof']
pins={}
for file,names in [('types','HashAlg HashAlg.len Rule RuleBroken RecordKind RecordKind.from_code'),('bytes','be16 be24'),('record','RECORD_HEADER_LEN RECORD_MAX_PLAIN RECORD_MAX_CIPHER HANDSHAKE_MAX_LEN Frame record_frame handshake_ready'),('handshake','HS_FINISHED HS_ALERT_WARNING HS_ALERT_FATAL HsReader hs_body hs_left hs_take hs_u8 hs_u16 hs_done hs_once hs_finished_size'),('handshake/client','hs_alert_level hs_alert_code')]:
    path=file+'.blood'
    local=(tls/path).read_bytes()
    original=subprocess.check_output(['git','-C',str(repo),'show',rev+':pkg/tls/'+path])
    hashes={}
    for name in names.split():
        s=decl(local,name)
        if s!=decl(original,name): sys.exit('changed '+name)
        parts.append(s)
        hashes[name]=sha(s.encode())
    pins[path]=dict(local=sha(local),original=sha(original),matched=hashes)

ref=subprocess.check_output(['git','-C',str(repo),'show',rev+':std/bytes.blood'])
support=['std.bytes.load_u16_le','std.bytes.load_u16_be','std.bytes.load_u24_be']
manifest=dict(revision=rev,files=pins,std=dict(original=sha(ref),matched={n:sha(decl(ref,n).encode()) for n in support}))
if manifest!=json.loads((here/'pins.json').read_text()): sys.exit('TLS source digest mismatch')
(out/'apps/vproof/body.blood').write_text('\n\n'.join(parts)+'\n')
std=out/'std/bytes.blood'
if std.exists():
    for name in support:
        if decl(std.read_bytes(),name)!=decl(ref,name):sys.exit('std changed: '+name)
    old='std.bytes.load_u16_le(bytes, at).swap_bytes()'
    new='(bytes[at].to_u16() << 8) | bytes[at + 1].to_u16()'
    if std.read_text().count(old)!=1 or old not in decl(ref,'std.bytes.load_u16_be'):
        sys.exit('unexpected std endian implementation')
    std.write_text(std.read_text().replace(old,new))
