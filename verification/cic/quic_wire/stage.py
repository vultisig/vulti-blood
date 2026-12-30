from pathlib import Path
import sys,re,hashlib,json,os
root,out=map(Path,sys.argv[1:])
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
for file,names in [('error','TransportError'),('varint','MAX_VARINT Varint VarintTooLarge varint_len decode_varint'),('wire','Chunk take_chunk chunk_bytes'),('packet_number','decode_packet_number'),('packet','check_reserved_bits')]:
    parts.extend(decl(file,name) for name in names.split())
# Fold byte I/O into one big-endian word. The loop decodes the low six
# bits of the first octet, then every following byte. The masks here are
# therefore 6, 14, 30 and 62 bits. Tags come directly from encode_varint.
encoder=decl('varint','encode_varint')
decoder=decl('varint','decode_varint')
if 'src[0] & 0x3f' not in decoder or '(value << 8) | src[i].to_u64()' not in decoder:
    sys.exit('Review the varint decoder projection')
tags=[0]+[int(x,16) for x in re.findall(r'push_u(?:16|32|64)_be\((0x[0-9a-f_]+) \| value',encoder)]
if len(tags)!=4: sys.exit('Missing varint case')
bounds=[int(x,16) for x in re.findall('if value < (0x[0-9a-f_]+)',decl('varint','varint_len'))]
if bounds != [64,16384,1073741824]: sys.exit('Unexpected varint bounds')
body=['fn roundtrip(value: u64) -> u64 {']
for i,tag in enumerate(tags):
    mask=(1 << (8*(1<<i)-2))-1
    value=f'({tag} | value)' if i else 'value'
    expr=f'{value} & {mask}'
    body.append('    '+(f'if value < {bounds[i]} {{ return {expr} }}' if i<3 else expr))
parts.append('\n'.join(body+['}']))
(out/'apps/vproof/body.blood').write_text('\n\n'.join(parts))
if (out/'bquic').is_dir():
    (out/'bquic/push.blood').write_text('namespace bquic\n'+decl('packet','push_packet_number')+'\n')
