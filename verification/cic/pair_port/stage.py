"""Pin the two implementations and extract their wire constants and assignments."""
from pathlib import Path
import hashlib
import json
import re
import sys

root,out=map(Path,sys.argv[1:])
here=Path(__file__).resolve().parent
ref=(here/'rust.json').read_bytes()
if hashlib.sha256(ref).hexdigest() != '39c14eefcd20d1d99166428c9d7190fb00cba36edd7abeae88c27125c392fa31':
    sys.exit('Unexpected Rust pairing or unlock input')
info=json.loads(ref)
r=info['declarations']
for harness in ('pairing','unlock'):
    if info['revision'] not in (root/f'harness/{harness}/Cargo.toml').read_text():
        sys.exit('Harness no longer points at the pinned original')

files=['pairing/pairing','unlock/shares_error'] + [
    'unlock/'+prefix+curve for curve in ('p256','p384','ed') for prefix in ('unlock_','shares_lagrange_')]
data={name:(root/'blood'/(name+'.blood')).read_bytes() for name in files}
if {k:hashlib.sha256(v).hexdigest() for k,v in data.items()} != json.loads((here/'blood.json').read_text()):
    sys.exit('Port changed. Compare and review guard projections before updating pins.')
p=data['pairing/pairing'].decode()
def fn(name,text=p):
    pos=text.index('fn '+name+'(')
    return text[pos:text.index('\n}',pos)+2]
def ordered(source,*tokens):
    at=0
    for token in tokens:
        at=source.index(token,at)+len(token)
def val(name):
    return re.search('const '+name+r': u(?:8|64) = (\d+)',p)[1]
def rust(name):
    return r['pairing.'+name]

code=['namespace vproof']
def const(name,number):
    code.append('const '+name+': u64 = '+str(number))
def emit(name,args,body,ty='u64'):
    code.append('fn '+name+'('+args+') -> '+ty+' {\n    '+body+'\n}')
const('LAST',val('LAST'))
const('R_CT',rust('CT_LEN'))
const('B_CT',val('CT_LEN'))
ordered(rust('finish'),'const FIXED: usize = 33 + P384_LEN + EK_LEN;', 'response.len() <= FIXED', 'let peer = dec(', 'let peer_eph = dec384(', 'split_signed(&response[FIXED..])?', 'find_pin(', 'check_pq(', 'ecdh384(', 'if !tag_ok', 'verify_both(')
ordered(fn('Initiator.finished'),'let fixed = EC_LEN + EPH_LEN + EK_LEN','response.len() <= fixed', 'let peer = dec(', 'let peer_eph = dec384(', 'split_signed(response, fixed)?','find_pin(', 'check_pq(', 'ecdh384(', 'if !tag_ok', 'verify_both(')
const('R_RESPONSE',33+int(rust('P384_LEN'))+int(rust('EK_LEN')))
const('B_RESPONSE',sum(int(val(x)) for x in ('EC_LEN','EPH_LEN','EK_LEN')))
ordered(rust('split_signed'),'pq_identity::PUBLIC_LEN + TAG_LEN + pq_identity::SIG_LEN','rest.len() <= fixed', 'Error::Malformed')
ordered(fn('split_signed'),'b.len() - at <= PQ_LEN + TAG_LEN + PQ_SIG_LEN','fail .Malformed')
const('R_SIGNED',int(r['pq_identity.PUBLIC_LEN'])+int(rust('TAG_LEN'))+int(r['pq_identity.SIG_LEN']))
const('B_SIGNED',sum(int(val(x)) for x in ('PQ_LEN','TAG_LEN','PQ_SIG_LEN')))
ordered(rust('find_pin'),'None => Ok(None)', '.find(|p| p.ec == *identity)', 'Error::UnknownDevice')
ordered(fn('find_pin'),'allowed else { return .None }','same_key(list[i].ec, identity)', 'fail .UnknownDevice')
ordered(rust('check_pq'),'if p.pq != *shown', 'Error::UnknownDevice')
ordered(fn('check_pq'),'if pinned != s', 'fail .UnknownDevice')
ordered(rust('verify_both'),'verify_message(', 'pq.verify(')
ordered(fn('verify_both'),'sig_of_der(', 'p256.verify(', 'if !good { fail .HandshakeFailed }', 'pq.verify(', 'fail .HandshakeFailed')
ordered(rust('complete'),'finish.len() <= CT_LEN','split_signed(&finish[CT_LEN..])?', 'check_pq(', 'confirm_initiator.ct_eq(tag)', 'Error::HandshakeFailed', 'verify_both(')
ordered(fn('Responder.completed'),'finish.len() <= CT_LEN','split_signed(finish, CT_LEN)?','check_pq(', 'believe(')
ordered(fn('believe'),'if !same_tag(', 'fail .HandshakeFailed','verify_both(')
ordered(rust('seal'),'.encrypt(', '&self.send.nonce()', 'aad: &self.session_id','Error::Malformed','self.send.counter.checked_add(1).ok_or(Error::Malformed)?','Ok(ct)')
ordered(fn('Session.seal'),'chacha20_poly1305_seal_into(key, s.send.nonce(), s.session_id, plaintext', 'fail .Malformed', 's.send.counter == LAST { fail .Malformed }', 's.send.counter = s.send.counter + 1')
ordered(rust('open'),'self.recv.counter.checked_add(1).ok_or(Error::Malformed)?','.decrypt(', '&self.recv.nonce()', 'aad: &self.session_id', 'Error::Decrypt','self.recv.counter = next')
ordered(fn('Session.open'),'s.recv.counter == LAST { fail .Malformed }','ciphertext.len() < 16 { fail .Decrypt }','chacha20_poly1305_open_into(key, s.recv.nonce(), s.session_id, ciphertext','fail .Decrypt','s.recv.counter = s.recv.counter + 1')
ordered(rust('nonce'),'[0u8; 12]', 'n[4..].copy_from_slice(&self.counter.to_be_bytes())')
ordered(fn('Direction.nonce'),'[u8; 12] = [0; 12]','store_u64_be_slice(mut n, 4, d.counter)')

# Extract Purpose's discriminants from the conversion arms, with 0 for a refusal.
tags={'Pair':1,'Unlock':2,'Reshare':3,'Share':4,'Sync':5,'Cosign':6}
for side,src,pattern in [('rust',rust('from_u8'),r'(\d+) => Ok\(Self::(\w+)\)'),('port',fn('Purpose.from_u8'),r'(\d+) => \.(\w+)')]:
    arms=re.findall(pattern,src)
    if len(arms)!=6 or 'Malformed' not in src: sys.exit('Unexpected purpose arms')
    emit(side+'_purpose','v: u8','match v { '+', '.join(k+' => '+str(tags[tag]) for k,tag in arms)+', _ => 0 }')
# Exact key-slot assignment for both sides with opaque keys represented by tags.
for side,initiator,responder,pattern in [
    ('rust',rust('finish'),rust('complete'),r'(?:send|recv): Direction::new\(&keys\.(\w+)\)'),
    ('port',fn('Initiator.answer'),fn('Responder.completed'),r'(?:send|recv): Direction.new\(keys\.(\w+)\)')]:
    def direction(src):
        ordered(src,'send: Direction','recv: Direction')
        a,b=re.findall(pattern,src)
        names={'initiator_to_responder':'i2r','responder_to_initiator':'r2i','i2r':'i2r','r2i':'r2i'}
        return 'if sending { '+names[a]+' } else { '+names[b]+' }'
    emit(side+'_role','initiator: bool, sending: bool, i2r: u64, r2i: u64',
         'if initiator { '+direction(initiator)+' } else { '+direction(responder)+' }')
labels=r'b"(vulti/hs2/[^"]+)"'
if re.findall(labels,rust('schedule')) != re.findall(labels,fn('schedule')):
    sys.exit('KDF labels differ')
for side,src,pat in [('rust',rust('schedule'),r'from_be_bytes\(code\) % ([\d_]+)'),('port',fn('schedule'),r'load_u32_be\(code, 0\) % (\d+)')]:
    emit(side+'_code','word: u32','word % '+re.search(pat,src)[1].replace('_',''),'u32')
ordered(r['unlock.combine'],'partials.len() < need','Error::NotEnoughDevices','&partials[..need]', 'check_ids(&ids)?','for p in used','p.epoch != public.epoch','Error::EpochMismatch','verification_share(p.id)','Error::BadPartial(p.id)','if !(ok1 && ok2)','Error::BadPartial(p.id)','lagrange_at_zero','C::public(acc)')
for curve in ('ed','p256','p384'):
    text=data['unlock/unlock_'+curve].decode()
    ordered(fn('combine',text),'partials.len() < need','fail .NotEnoughDevices','for i in 0..need { ids.push(partials[i].id) }','check_ids(ids)?','for i in 0..need','p.epoch != public.epoch','fail .EpochMismatch','verification_share(p.id)','BadPartial { device: p.id }','if !(ok1 && ok2)','BadPartial { device: p.id }','lagrange_at_zero','public(acc)?')
    ordered(fn('challenge',text),*(f'encode({field}, mut b[{i}])' for i,field in enumerate(['vs','ephemeral','point','a1','a2'])), 'hash_to_scalar(DLEQ_DST, [who, b[0], b[1], b[2], b[3], b[4]])')
    if r['unlock.DLEQ_DST'] not in text: sys.exit('Unlock transcript domain changed')

# Fixed portions of every pairing frame. Return the component containing
# the indexed byte. The final DER field has caller-supplied effective width.
def layout(name, fields, der=False):
    end = 0
    body = []
    for tag,width in fields:
        end += width
        body.append(f'if pos < {end} {{ return {tag} }}')
    if der:
        body.append(f'if pos - {end} < width {{ return 8 }}')
    body.append('0')
    emit(name, 'pos: u64'+(', width: u64' if der else ''), '\n    '.join(body))

ordered(rust('to_bytes'),'[VERSION, self.purpose as u8]','&self.session_id','&enc(&self.identity)','&enc384(&self.ephemeral)','&self.secret')
ordered(fn('Offer.put'),'out[0] = VERSION','out[1] = o.purpose.to_u8()', 'out[2..18], o.session_id', 'o.identity, mut out[18..51]', 'o.ephemeral, mut out[51..100]', 'out[100..116], o.secret')
if val('VERSION') != rust('VERSION'): sys.exit('Offer versions differ')
layout('rust_offer_wire',[(9,1),(10,1),(11,16),(1,33),(2,int(rust('P384_LEN'))),(12,16)])
bounds = [(int(i),int(j)) for i,j in re.findall(r'out\[(\d+)\.\.(\d+)\]', fn('Offer.put'))]
layout('port_offer_wire',[(9,1),(10,1)]+[(tag,j-i) for tag,(i,j) in zip((11,1,2,12),bounds)])
ordered(rust('respond'),'let mut response = enc(&me).to_vec()', '&enc384(&eph_public)','response.extend_from_slice(pair.pk())','&my_pq_public.0','&tag','&my_pq.sign','&identity.sign')
ordered(rust('finish'),'let mut finish = ct.as_slice().to_vec()', '&my_pq_public.0', '&keys.confirm_initiator', '&my_pq.sign', '&identity.sign')
ordered(fn('respond_as'),'out.push_bytes(enc(me))','out.push_bytes(enc384(eph_public))','out.push_bytes(ek)','out.push_bytes(my_public.bytes)','out.push_bytes(tag)','sign_both(')
ordered(fn('Initiator.answer'),'out.push_bytes(ct)','out.push_bytes(my_public.bytes)','out.push_bytes(keys.confirm)','sign_both(')
ordered(fn('sign_both'),'out.push_bytes(s)','Identity.sign(message, mut der)','if n < 0','out.push_bytes(der[0..std.num.min(n.to_u64(), SIG_ROOM)])')
r_tail=[(5,int(r['pq_identity.PUBLIC_LEN'])), (6,int(rust('TAG_LEN'))),(7,int(r['pq_identity.SIG_LEN']))]
b_tail=[(5,int(val('PQ_LEN'))),(6,int(val('TAG_LEN'))),(7,int(val('PQ_SIG_LEN')))]
layout('rust_reply_wire',[(1,33),(2,int(rust('P384_LEN'))),(3,int(rust('EK_LEN')))]+r_tail,True)
layout('port_reply_wire',[(1,int(val('EC_LEN'))),(2,int(val('EPH_LEN'))),(3,int(val('EK_LEN')))]+b_tail,True)
layout('rust_finish_wire',[(4,int(rust('CT_LEN')))]+r_tail,True)
layout('port_finish_wire',[(4,int(val('CT_LEN')))]+b_tail,True)
emit('der_width','n: u64',f'if n <= {val("SIG_ROOM")} {{ n }} else {{ {val("SIG_ROOM")} }}')

# Admission of a contribution, before DLEQ construction. Point operations
# and signatures are supplied by the respective backends.
ordered(r['unlock.contribution'],'verification_share(share.id)','Error::BadDeviceId','let point = C::public','let mut k =','let a1 = C::public','let a2 = C::public','id: share.id','epoch: share.public.epoch')
ordered(r['unlock.challenge'],'DLEQ_DST','&[id]',*(f'C::encode({x})' for x in ['vs','ephemeral','point','a1','a2']))
ordered(r['group.lagrange_at_zero'],'check_ids(ids)?','!ids.contains(&id)','Error::BadDeviceId','den.invert()','Error::BadDeviceId')
for curve in ('ed','p256','p384'):
    source=data['unlock/unlock_'+curve].decode()
    ordered(fn('contribution',source),'verification_share(share.id)', 'fail .BadDeviceId', 'let point =', 'random_scalar()?', 'let a1 =', 'let a2 =','id: share.id','epoch: share.public.epoch')
    ordered(fn('lagrange_at_zero',data['unlock/shares_lagrange_'+curve].decode()),'check_ids(ids)?','contains(ids, id)','fail .BadDeviceId')
code.append((here/'projections.blood').read_text())
(out/'apps/vproof/body.blood').write_text('\n\n'.join(code))
