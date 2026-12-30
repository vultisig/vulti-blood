"""Stage Vulti declarations unchanged in one proof namespace."""
from pathlib import Path
import sys
import re

root, out = map(Path,sys.argv[1:3])
targets=sys.argv[3:]
pkg=out/'apps/vproof'
spec=pkg/'specs'
spec.mkdir(parents=True,exist_ok=True)
body=['namespace vproof']
def declaration(file,name):
    lines=(root/'blood/net'/(file+'.blood')).read_text().splitlines()
    index,=[i for i,line in enumerate(lines) if re.match(r'^(?:(?:priv|pub) )?(?:const|fn|struct|enum) '+name+r'(?![.\w])',line)]
    start=index-1 if index>0 and lines[index-1].startswith('@') else index
    end=index
    if lines[index].endswith('{'):
        end=lines.index('}',index)
    text='\n'.join(lines[start:end+1])
    if text not in body: body.append(text)

def contract(file,name,args,ret,post,pre='',deps=()):
    if name not in targets: return
    for dep in deps:
        if isinstance(dep,str): declaration(file,dep)
        else: declaration(*dep)
    declaration(file,name)
    prefn=f'priv fn {name}_pre({args}) -> bool {{ {pre} }}' if pre else ''
    attr=f'pre: {name}_pre, ' if pre else ''
    (spec/(name+'_spec.blood')).write_text(f'''namespace vproof
{prefn}
priv fn {name}_post({args}, ret: {ret}) -> bool {{ {post} }}
@derive(Copy)
@verify.Contract(target: {name}, {attr}post: {name}_post, total: true)
priv struct {name.title().replace('_','')}Spec {{}}
''')

q='iroh/quic/'
contract('iroh/node/handles','app_kind','kind: u8','Option<Kind>',
    'match ret { .Some(k) => match k { .Qr => kind == 0, .Sync => kind == 1 }, .None => kind >= 2 }',
    deps=[('iroh/node/node','Kind')])
contract(q+'varint','varint_len','value: u64','Result<u64, VarintTooLarge>',
    '''match ret {
        .Ok(n) => if value < 64 { n == 1 } else if value < 16384 { n == 2 } else if value < 1073741824 { n == 4 } else { value < 4611686018427387904 && n == 8 }
        .Err(e) => e.value == value && value >= 4611686018427387904
    }''', deps=['MAX_VARINT','VarintTooLarge'])
contract(q+'congestion','min_window','datagram: u64','u64','ret == datagram + datagram','datagram >= 1200 && datagram <= 65527')
contract(q+'congestion','initial_window','datagram: u64','u64','if datagram <= 1472 { ret == 10 * datagram } else if datagram <= 7360 { ret == 14720 } else { ret == 2 * datagram }','datagram >= 1200 && datagram <= 65527')
contract(q+'messages','message_frame_limit','buffer: u64','u64','if buffer >= 65536 { ret == 65535 } else { ret == buffer }',deps=['MAX_MESSAGE_FRAME'])
contract(q+'stream_receive','is_worth_raising','limit: u64, wanted: u64, window: u64','bool',
    'if limit >= wanted { !ret } else { ret == (wanted - limit >= window / 4) }')
contract('wireguard/tunnel','is_due','t: Option<u64>, now: u64','bool','match t { .Some(at) => ret == (now >= at), .None => !ret }')
contract('libtailcat/text','digit','b: u8','u8','if 48 <= b && b < 58 { ret == b - 48 } else if 65 <= b && b < 71 { ret == (b - 65) + 10 } else if 97 <= b && b < 103 { ret == (b - 97) + 10 } else { ret == 255 }')
contract('libtailcat/proxy','is_word','c: u8','bool','ret == ((48 <= c && c < 58) || (65 <= c && c < 91) || (97 <= c && c < 123))')
contract('tcaddr/tcaddr','lower','b: u8','u8','if b > 64 && b < 91 { ret == b + 32 } else { ret == b }')
contract('nacl/nacl','made','want: u64','u64','if want <= 128 { ret == 128 } else { ret == 512 }','',deps=['STREAM'])
msg=q+'tls/message'
contract(msg,'max_body_len','ty: u8','u64',
    'if ty == 2 { ret == 8192 } else if ty == 11 || ty == 13 { ret == 65536 } else if ty == 15 { ret == 1028 } else if ty == 20 { ret == 48 } else { ret == 16384 }',
    deps=['SERVER_HELLO','CERTIFICATE','CERTIFICATE_REQUEST','CERTIFICATE_VERIFY','FINISHED'])
contract(msg,'body_of','msg: [u8]','Reader','ret.at == 4 && ret.end == msg.len && ret.at <= ret.end','msg.len >= 4',deps=['Reader'])
contract(msg,'left','r: Reader','u64','ret == r.end - r.at','r.at <= r.end',deps=['Reader'])
contract(msg,'binders_len','binder_len: u64','u64','ret == binder_len + 3 && ret <= 258','binder_len <= 255')
contract(q+'tls/transport_parameters','check_range','value: u64, min: u64, max: u64, id: u64','Result<(), ParameterError>',
    'match ret { .Ok(_) => min <= value && value <= max, .Err(e) => match e { .Invalid { id: got } => got == id && (value < min || value > max), _ => false } }',deps=['ParameterError'])
contract(q+'frame','check_data_end','offset: u64, len: u64','Result<(), TransportError>',
    'match ret { .Ok(_) => offset < 4611686018427387904 && len <= 4611686018427387903 - offset, .Err(e) => e is .FrameEncodingError && (offset >= 4611686018427387904 || len > 4611686018427387903 - offset) }',
    deps=[(q+'varint','MAX_VARINT'),(q+'error','TransportError')])
contract(q+'frame','may_carry','kind: PacketKind, frame_type: u64','bool',
    'match kind { .OneRtt => ret, .ZeroRtt => ret == !(frame_type == 2 || frame_type == 3 || frame_type == 6 || frame_type == 7 || frame_type == 25 || frame_type == 27 || frame_type == 30), _ => ret == (frame_type <= 3 || frame_type == 6 || frame_type == 28) }',
    deps=[(q+'packet','PacketKind')])
if 'relay_limit' in targets:
    declaration('tailcat/node','State')
    node=(root/'blood/net/tailcat/node.blood').read_text()
    fields=[]
    for field in ('state','began','joined_at','let_in','relay_heard'):
        line,=[s for s in node.splitlines() if s.startswith('    '+field+': ')]
        fields.append(line)
    body.append('struct Node {\n'+'\n'.join(fields)+'\n}')
contract('tailcat/node','relay_limit','n: Node','u64',
    'match n.state { .Joining => ret == n.began + 10000, .Rejoining => ret == n.began + 10000, _ => if n.let_in { ret == n.relay_heard + 120000 } else { ret == n.joined_at + 10000 } }',
    'n.began <= 18446744073709541615 && n.joined_at <= 18446744073709541615 && n.relay_heard <= 18446744073709431615',
    deps=['JOIN_FOR','RELAY_FOR'])
contract(q+'datagram_size','smaller_size','lost: u64','u64','ret >= 1200 && ret < lost','lost > 1200 && lost <= 65527',
    deps=['ETHERNET_DATAGRAM','TUNNEL_DATAGRAM',(q+'connection_send','BASE_DATAGRAM')])
(pkg/'body.blood').write_text('\n\n'.join(body)+'\n')
assert len(list(spec.glob('*_spec.blood'))) == len(targets)
