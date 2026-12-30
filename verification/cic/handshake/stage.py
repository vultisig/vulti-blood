"""Extract dispatch code and project fallible handlers onto control outcomes."""
import hashlib
import json
from pathlib import Path
import re
import sys

root, out = map(Path, sys.argv[1:])
net = root / 'blood/net'
pins = {}

def src(path):
    return (net / (path + '.blood')).read_text()

def block(path, name):
    text = src(path)
    start = re.search(r'^(?:priv |pub )?(?:fn|enum) ' + re.escape(name) + r'(?=\(| )', text, re.M).start()
    body = text[start:text.index('\n}', start)+2]
    pins[path + '/' + name] = hashlib.sha256(body.encode()).hexdigest()
    return body

def check_order(text, *snippets):
    pos = 0
    for item in snippets:
        pos = text.index(item, pos) + len(item)

def emit(name, params, result, *lines):
    code.append('priv fn ' + name + '(' + params + ') -> ' + result +
                ' {\n    ' + '\n    '.join(lines) + '\n}')

tls = 'iroh/quic/tls/'
c, s = tls + 'client', tls + 'server'
code = ['namespace vproof']
for name in ('CLIENT_HELLO', 'SERVER_HELLO', 'NEW_SESSION_TICKET', 'ENCRYPTED_EXTENSIONS',
             'CERTIFICATE', 'CERTIFICATE_REQUEST', 'CERTIFICATE_VERIFY', 'FINISHED'):
    code.append(re.search('^priv const ' + name + ': .*$', src(tls+'message'), re.M)[0])
code.append('@derive(Copy)\n' + re.search('^pub enum Level .*$',src(tls+'secrets'),re.M)[0])
for file, name in ((c, 'Phase'), (s, 'ServerPhase')):
    code.append('@derive(Copy)\n'+block(file,name).replace('HandshakeError','u8').replace('[u8; 32]', 'u8'))
code += ['@derive(Copy)\npriv struct State { phase: Phase, certificate_requested: bool }',
         block(c,'reading_level'), block(s,'client_level'), block(c,'expects')]
server = block(s,'read_client_messages')
expr = server.split('let expected = ')[1].split('\n        if st.inbox')[0]
emit('server_expects','phase: ServerPhase, ty: u8','bool',
     expr.replace('st.phase', 'phase').replace('bytes[at]','ty'))

# Certificate and Finished handler guard projections, ordered as in the handlers.
raw = block(c,'on_raw_key')
check_order(raw, 'read_raw_key(msg)? else { fail', 'if st.raw.is_empty_linear() { fail',
            'if key != st.raw[0].server { fail', 'st.phase = .CertificateVerify')
check_order(block(tls+'raw_key','read_raw_key'), 'if entries.len() != 1 { fail', 'spki_key(msg[', '?? fail')
check_order(block(tls+'raw_key','spki_key'), 'if der.len() != SPKI_LEN || !std.bytes.eq(der[..12], SPKI_HEAD) { return .None }', 'der[12..]', '.Some(key)')
check_order(src(tls+'raw_key'), 'priv const SPKI_HEAD: [u8; 12] = [0x30, 0x2a, 0x30, 0x05, 0x06, 0x03, 0x2b, 0x65, 0x70, 0x03, 0x21, 0x00]', 'priv const SPKI_LEN: u64 = 44')
pin_args = 'single: bool, length: u64, prefix_ok: bool, empty: bool, different: bool'
emit('iroh_pin',pin_args,'bool',
     'if !single { return false }', 'if length != 44 || !prefix_ok { return false }',
     'if empty { return false }', 'if different { return false }', 'true')
finished = block(s, 'on_client_finished')
check_order(finished,'if msg.len() != st.finished.len() { fail', 'if !std.crypto.ct_eq(st.finished, msg) { fail', 'st.phase = .Complete')
emit('server_finished', 'length: u64, expected: u64, matches: bool', 'bool',
     'if length != expected { return false }', 'if !matches { return false }', 'true')
check_order(block(c,'on_finished'), 'if msg.len() != 4 + len { fail', 'let matches = std.crypto.ct_eq(want, msg)',
            'if !matches { fail', 'finish_peer(mut st, suite)?', 'st.phase = .Complete')
check_order(block(c,'finish_peer'), 'st.leaf, .None) ?? fail', 'st.transport_parameters, .None) ?? fail',
            'if st.scheme is .None && !st.is_resumed { fail', 'st.peer = .Some')
emit('client_finished', 'length: u64, hash_len: u64, matches: bool, rest_ok: bool, leaf: bool, params: bool, scheme: bool, resumed: bool','bool',
     'if length != 4 + hash_len { return false }','if !matches { return false }','if !rest_ok { return false }',
     'if !leaf { return false }','if !params { return false }','if !scheme && !resumed { return false }','true')

# Prefix of continue_as_client through Connected. No assignment on rejection.
check_order(block('iroh/quic/connection_handshake','continue_as_client'),
            'if !c.handshake.client[0].is_complete() || c.connected { return }', 'accept_parameters(mut c) catch',
            'c.connected = true', 'push_event(mut c.events, .Connected)')
emit('quic_connect','connected: u64, complete: bool, accepted: bool','u64',
     'if !complete || connected == 1 { return connected }', 'if !accepted { return connected }', '1')
check_order(block(s,'ServerHandshake.take_receive_secret'), 'if !h.is_complete() { return .None }',
            'std.mem.replace(mut h.slot[0].receive_secret, .None)')
emit('quic_slot','slot: u64, complete: bool','u64',
     'if !complete { return slot }', '0')
emit('quic_release','slot: u64, complete: bool','bool',
     'if !complete { return false }', 'slot == 1')
check_order(block('tls/handshake/wire','hs_on_finished_inner'), 'leaf.scheme ?? fail', 'hs_check_finished(', 'if trailing { fail', 'PeerInfo {')
check_order(block('tls/handshake','hs_check_finished'), 'let matches = std.crypto.ct_eq(', 'if !matches { fail')
emit('tls_peer','scheme: bool, matches: bool, trailing: bool','bool',
     'if !scheme { return false }','if !matches { return false }','if trailing { return false }','true')
check_order(block('secure/channel','Channel.verdict'),'std.mem.replace(mut c.phase, Phase.Over)',
            '.Judging { session, last, .. }', 'if !yes', 'fail .BadCertificate', 'put(mut c, .Open', 'put(mut c, move other)')
emit('tls_verdict','phase: u64, yes: bool','u64',
     'if phase != 1 { return phase }','if !yes { return 0 }','2')
tail = 'tailcat/node'
for name in ('HELLO_LEN','MAX_PEERS'):
    code.append(re.search(r'^(?:pub )?const '+name+r': .*$',src(tail),re.M)[0])
check_order(block(tail,'packet'), 'if n.server && is_meow(d, 1)', 'if d.len() < HELLO_LEN || std.bytes.eq(d[37..69], [0u8; 32]) { return }',
            'if n.welcome.len() > 0 && !n.welcome.contains(from) { return }', 'if welcome(mut n, from, d[37..69], now)')
emit('tailcat_hello','length: u64, zero_key: bool, entries: u64, listed: bool','bool',
     'if length < HELLO_LEN || zero_key { return false }','if entries > 0 && !listed { return false }','true')
check_order(block(tail,'welcome'),'if by_key(n, from) is .Some(i)', 'return true', 'if n.peers.len() >= MAX_PEERS',
            'if place is .None { return false }','let .Some(t) = made else { return false }','if place is .Some(i)',
            'n.peers.push_linear(p)','true')
emit('tailcat_welcome','known: bool, count: u64, place: bool, made: bool','bool',
     'if known { return true }', 'if count >= MAX_PEERS { if !place { return false } }','if !made { return false }','true')
pin_file = Path(__file__).with_name('functions.json')
if pins != json.loads(pin_file.read_text()):
    sys.exit('Protocol handler changed. Review all projections before updating the function pins.')

reference_file = pin_file.parent/'originals/sources.json'
if hashlib.sha256(reference_file.read_bytes()).hexdigest() != 'f66ed822f25a1dff0c2e839c483d5fd266b1bbdef55f8d39756659f8fc1d543a':
    sys.exit('Original source manifest changed.')
refs = json.loads(reference_file.read_text())
if any(item not in code for item in refs['constants']) or '@derive(Copy)\n'+refs['level'] not in code:
    sys.exit('QUIC message constants or level differ from upstream.')
for key, item in refs['functions'].items():
    data = item.get('original')
    if data is None:
        if pins[key] != item['sha256']:
            sys.exit('Upstream declaration mismatch: '+key)
    elif key != 'onMeow' and hashlib.sha256(data.encode()).hexdigest() != item['sha256']:
        sys.exit('Original declaration mismatch: '+key)

def original(name):
    return refs['functions'][name]['original']

check_order(original('verify_server_cert'), 'ServerName::DnsName', 'name::decode', 'if !intermediates.is_empty()',
            'public_key_to_spki(', 'alg_id::ED25519', 'if remote_public_spki != end_entity_as_spki', 'Ok(ServerCertVerified')
emit('rust_pin',pin_args,'bool',
     'if empty { return false }','if !single { return false }',
     'if length != 12 + 32 || !prefix_ok || different { return false }','true')

# Replay the old server dispatch and the new one on all shared phases.
old_server = original(s+'/read_client_messages')
old_expr = old_server.split('let expected = ')[1].split('\n        if st.inbox')[0]
old_phase = original(s+'/ServerPhase').replace('ServerPhase','OldPhase').replace('HandshakeError','u8')
code.append('@derive(Copy)\n'+old_phase)
old_match = old_expr.replace('st.phase','phase').replace('bytes[at]','ty')
new_match = expr.replace('st.phase','current').replace('bytes[at]', 'ty')
emit('server_dispatch_parity','phase: OldPhase, ty: u8','bool',
     'let old = '+old_match,
     '''let current: ServerPhase = match phase {
        .ClientHello => .ClientHello
        .Finished => .Finished
        .Complete => .Complete
        .Failed(error) => .Failed { error }
    }''',
     'let port = '+new_match, 'if old { if !port { return false } } else if port { return false }', 'true')
old_level=original(s+'/client_level')
if old_level != block(s,'client_level').replace('.ClientKey | .ClientProof(_) | ', ''):
    sys.exit('Server encryption level changed beyond the two raw-key states.')

# Compare the handler tails under the original configurations.
peer = block('tls/handshake/wire','hs_on_finished_inner')
if peer.replace(', certs: std.mem.replace(mut fl.chain, [])','') != original('tls/handshake/wire/hs_on_finished_inner'):
    sys.exit('TLS PeerInfo has more changes than the retained chain.')
check_order(original('tls/handshake/wire/hs_on_finished_inner'), 'leaf.scheme ?? fail', 'hs_check_finished(', 'if trailing { fail', 'PeerInfo {')
emit('old_tls_peer','scheme: bool, matches: bool, trailing: bool','bool',
     'if !scheme { return false }','if !matches { return false }','if trailing { return false }','true')
finished = block(c,'on_finished')
without_raw = finished[:finished.index('    if st.certificate_requested && st.hello.raw')] + '    ' + finished[finished.index('if st.certificate_requested {'):]
if without_raw != original(c+'/on_finished'):
    sys.exit('QUIC Finished has changes beyond the raw-proof branch.')

# Go side of a new client's ping. Caller has checked the magic and the ping
# type. No pending or cached admission. The callback implements this list.
go_ping = original('ParseMeowPing')
check_order(go_ping, 'if len(pkt) < 4+1+key.NodePublicRawLen+key.DiscoPublicRawLen', 'if pkt[4] != meowTypePing',
            'if discoKey.IsZero()', 'return nodeKey, discoKey, true')
check_order(original('onMeow'), 'if _, ok := b.clients[src]; ok', 'if b.allowClient != nil',
            'if b.pendingAllow[src]', 'allowed := b.allowClient(src)', 'if !allowed', 'return false')
size = go_ping.split('if len(pkt) < ')[1].split(' {')[0]
for name,width in refs['widths'].items():
    size = size.replace('key.'+name+'PublicRawLen',str(width))
emit('go_hello','length: u64, zero_key: bool, entries: u64, listed: bool','bool',
     'if length < '+size+' { return false }', 'if zero_key { return false }',
     'if entries != 0 { if !listed { return false } }', 'true')
(out / 'apps/vproof/body.blood').write_text('\n\n'.join(code)+'\n')
