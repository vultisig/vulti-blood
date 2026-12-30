from pathlib import Path
import sys,re,hashlib,json,os
root,out=map(Path,sys.argv[1:3])
here=Path(__file__).resolve().parent
quic=root/'blood/net/iroh/quic'
pins=json.loads((here/'bquic.json').read_text())
if pins['revision'] not in (quic.parent/'THIRD-PARTY.md').read_text():
    sys.exit('bquic revision changed')
trees=[quic]
if os.environ.get('BQUIC_SRC'):
    trees.append(Path(os.environ['BQUIC_SRC'])/'pkg/bquic')
for tree in trees:
    for path,sha in pins['files'].items():
        if hashlib.sha256((tree/path).read_bytes()).hexdigest()!=sha:
            sys.exit('Original bquic digest mismatch: '+str(tree/path))
parts=['namespace vproof']
def decl(path, name):
    src=(quic/(path+'.blood')).read_text()
    lines=src.splitlines()
    i,=[i for i,line in enumerate(lines) if re.match(r'^(?:(?:priv|pub) )?(?:fn|enum|struct|const) '+name+r'(?![.\w])',line)]
    j=lines.index('}',i) if lines[i].endswith('{') else i
    if lines[i-1].startswith('@'): i-=1
    return '\n'.join(lines[i:j+1])
import shutil
parts.append(decl('varint','MAX_VARINT'))
decoder=decl('packet_number','decode_packet_number')
spec=['namespace vproof']
expected='    let window: u64 = 1 << (8 * len)'
start=decoder.index(expected)
suffix=decoder[decoder.index('    // The RFC'):]
if 'let near = (expected & ~(window - 1)) | truncated' not in decoder: sys.exit('check alignment')
for width in [1,2,3,4]:
    w=1<<(8*width)
    h=w//2
    f=f'recover{width}'
    parts.append(f'''priv fn {f}(number: u64, expected: u64) -> Option<u64> {{
    let window: u64 = {w}
    let truncated: u64 = number % {w}
    let half: u64 = {h}
    let near = (expected / {w}) * {w} + truncated
'''+suffix)
    spec.append(f'''priv fn fits{width}(number: u64, expected: u64) -> bool {{
    number <= 4611686018427387903 && expected <= 4611686018427387904 &&
    expected < number + {h} && number <= expected + {h}
}}
priv fn same{width}(number: u64, expected: u64, ret: Option<u64>) -> bool {{
    match ret {{ .Some(n) => n == number, .None => false }}
}}
@derive(Copy)
@verify.Contract(target: {f}, pre: fits{width}, post: same{width}, total: true)
priv struct Recover{width} {{}}''')
dst=out/'apps/vproof'
for folder in ('specs','proofs'): (dst/folder).mkdir(parents=True,exist_ok=True)
shutil.copyfile(here/'package.blood',dst/'package.blood')
shutil.copyfile(here/'numbers.proof',dst/'proofs/numbers.proof')
(dst/'body.blood').write_text('\n'.join(parts)+'\n')
(dst/'specs/number_spec.blood').write_text('\n'.join(spec)+'\n')
if (out/'bquic').is_dir():
    runtime=['namespace bquic',decl('varint','MAX_VARINT'),decl('packet_number','packet_number_len'),decoder]
    runtime += [decl('wire',n) for n in ['Chunk','chunk_bytes','take_chunk']]
    runtime += [decl('packet',n) for n in ['PacketKind','ProtectedPacket','UncoveredHeader','push_packet_number','read_header']]
    (out/'bquic/header.blood').write_text('\n'.join(runtime)+'\n')
    ids=(quic/'tls/connection_id.blood').read_text()
    (out/'bquic/connection_id.blood').write_text(ids[:ids.index('priv const MAX_CONNECTION_ID_LEN:')]+decl('tls/connection_id','MAX_CONNECTION_ID_LEN')+'\n')
if len(sys.argv)>3 and sys.argv[3]=='sender':
    (dst/'body.blood').write_text('\n'.join(parts[:2]+[decl('packet_number','packet_number_len'),(here/'sender.blood').read_text()])+'\n')
    shutil.copyfile(here/'sender_spec.blood',dst/'specs/number_spec.blood')
    shutil.copyfile(here/'sender.proof',dst/'proofs/numbers.proof')
