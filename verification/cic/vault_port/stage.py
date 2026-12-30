"""Pin both emergency modules and lower their admission and restore decisions."""
import hashlib, os, re, shutil, subprocess, sys
from pathlib import Path

root, group = Path(sys.argv[1]), sys.argv[2]
here = Path(__file__).resolve().parent
rev = '3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8'
repo = Path(os.environ.get("VULTI_RUST") or sys.exit("Set VULTI_RUST to a clone of github.com/vultisig/vulti that holds 3f6bfc16"))
if not re.search('^vulti-core = .*rev = "'+rev+'"', (root/'harness-emergency/Cargo.toml').read_text(), re.M):
    raise ValueError("review emergency harness pin")
source = {}
for row in (here/'sources.sha256').read_text().splitlines():
    digest, path = row.split()
    raw = (subprocess.check_output(['git','-C',str(repo),'show',rev+':'+path])
           if path.startswith(('crates/','apple/')) else (root/path).read_bytes())
    if hashlib.sha256(raw).hexdigest() != digest:
        raise ValueError('review source before rebuilding: '+path)
    source[path] = raw.decode()
b, r = source['blood/emergency/emergency.blood'], source['crates/vulti-core/src/emergency.rs']
mac,ffi=source['mac/blood-ffi/emergency.blood'],source['crates/vulti-ffi/src/lib.rs']
ui,swift=source['blood/ui_app/core/keys.blood'],source['apple/Shared/Core/EmergencyKey.swift']
def between(text,start,end):
    a = text.index(start) + len(start)
    return text[a:text.index(end,a)]

def require(text,*steps):
    pos = 0
    for line in steps:
        pos = text.index(line,pos)+len(line)

def rust_const(name):
    terms = re.search(r'const '+name+r': (?:DeviceId|u8|usize) = (.+);',r)[1]
    return sum(int(t) if t.isdigit() else rust_const(t) for t in terms.split(' + '))

pkg = Path('apps/vproof')
(pkg/'specs').mkdir(parents=True)
shutil.copyfile(here.parent/'key_port/package.blood', pkg/'package.blood')
body = ['namespace vproof']
specs = ['namespace vproof']
names = []
def emit(name, args, implementation, post, kind='bool',pre=None):
    if implementation:
        body.append(f'fn {name}({args}) -> {kind} {{\n    {implementation}\n}}')
    guard=''
    if pre:
        specs.append(f'priv fn pre_{name}({args}) -> bool {{ {pre} }}')
        guard=f'pre: pre_{name}, '
    specs.append(f'''priv fn rust_{name}({args}, ret: {kind}) -> bool {{ {post} }}
@derive(Copy)
@verify.Contract(target: {name}, {guard}post: rust_{name}, total: true)
priv struct {name.title().replace('_','')}Spec {{}}
''')
    names.append(name+'.verified')

# The Rust constants and the Blood declarations are separate inputs.
body += re.findall(r'^(?:pub )?const \w+: (?:u8|u64) = .*$',b,re.M)
ids = between(r, 'const KEY_IDS: [DeviceId; 2] = [', '];').split(', ')
ia, ib = map(rust_const, ids)
require(b, f'const KEY_IDS: [u8; 2] = [{ia}, {ib}]')
def proof(name):
    (pkg/'proofs').mkdir(exist_ok=True)
    shutil.copyfile(here/(name+'.proof'),pkg/'proofs'/(name+'.proof'))

if group=='phrase':
    require(r,'fn passphrase_bytes(', 'let p = passphrase.trim();','if p.chars().count() < MIN_PASSPHRASE {', 'return Err(Error::BadPassphrase);','Ok(p.as_bytes())')
    require(b,'fn long_enough(p: [u8])', 'let n: u64 = 0','for b in p { n = n + if b & 0xC0 == 0x80 { 0 } else { 1 } }', 'n >= MIN_PASSPHRASE','let pass: [u8] = trim(passphrase)','if !long_enough(pass) { fail .BadPassphrase }')
    inc=between(b,'for b in p { n = ',' }\n    n >= MIN_PASSPHRASE')
    end=between(b,'for b in p { n = ','\n}').splitlines()[-1].strip()
    emit('step','n: u64, b: u8',inc,
         'if b >= 128 && b < 192 { ret == n } else { ret == n + 1 }','u64','n < 18446744073709551615')
    emit('accept','n: u64',end,
         f'ret == (n >= {rust_const("MIN_PASSPHRASE")})')
    emit('char_step','n: u64, b: u8','if b < 128 || b >= 192 { return n + 1 }\n    n',
        'if b >= 128 && b < 192 { ret == n } else { ret == n + 1 }','u64','n < 18446744073709551615')
    proof('byte')
    names.append('step.history')
elif group=='space':
    sys.dont_write_bytecode=True
    from oracle import check
    check(r, Path.cwd())
    require(b,'pub fn trim(s: str)', 'if !is_white_space(d.c) { break }', 'if !is_white_space(std.text.decode_char(s, at).c) { break }')
    start=b.index('pub fn is_white_space(')
    body.append(b[start:b.index('\n}',start)+2])
    emit('is_white_space','c: u32',None,'''if ret {
        (c > 8 && c < 14) || c == 32 || c == 133 || c == 160 || c == 5760 ||
        (c > 8191 && c < 8203) || c == 8232 || c == 8233 || c == 8239 || c == 8287 || c == 12288
    } else {
        (c <= 8 || c >= 14) && c != 32 && c != 133 && c != 160 && c != 5760 &&
        (c <= 8191 || c >= 8203) && c != 8232 && c != 8233 && c != 8239 && c != 8287 && c != 12288
    }''')
    proof('space')
elif group=='seal':
    require(ffi,'fn passphrase_ok(', 'passphrase.trim().chars().count() < vulti_core::emergency::MIN_PASSPHRASE', '"passphrase too short"','normalize_vault_name(passphrase).ok()', '== vulti_core::vaults::normalize_vault_name(vault_name).ok()', '"passphrase is the vault name"', 'pub fn seal_emergency_key(', 'passphrase_ok(&passphrase, &vault_name)?', 'pub fn seal_emergency_code(', 'passphrase_ok(&passphrase, &vault_name)?', 'vulti_core::emergency::seal_emergency_code(', 'pub fn decoy_emergency_code(', 'passphrase_ok(&passphrase, &vault_name)?', 'pub fn decoy_emergency_key(', 'passphrase_ok(&passphrase, &vault_name)?')
    require(mac,'fn wrong_passphrase(', 'let p: [u8] = emergency.trim(passphrase)', 'for b in p { chars = chars + if b & 0xC0 == 0x80 { 0 } else { 1 } }', 'if chars < emergency.MIN_PASSPHRASE { return .Some("passphrase too short") }', 'let name = normal(vault_name)','let same = match normal(passphrase)', 'let same = std.bytes.eq(a, b)',' .None => false,', '.None => name.is_none()', 'if same { .Some("passphrase is the vault name") }', 'fn sealing(', 'if out.len() < room { return TOO_SMALL }', 'if wrong_passphrase(p, v) is .Some(why)', 'match what {', 'made = try emergency.seal_emergency_code(k.share, spare, p)')
    require(swift,'static func problem(', 'passphrase.trimmingCharacters(in: .whitespacesAndNewlines).count < minLength', 'if let a = try? normalizeVaultName(name: passphrase), let b = try? normalizeVaultName(name: name), a == b')
    require(ui,'fn problem(', 'while at < p.len() { at = p.next_grapheme(at); n += 1 }','if n < emergency.MIN_PASSPHRASE { return .Some(.Short) }', 'if same_name(passphrase, name) { return .Some(.Name) }','fn same_name(', 'let .Some(x) = normal(a) else { return false }', 'let .Some(y) = normal(b) else { return false }', 'x == y')
    count=rust_const('MIN_PASSPHRASE')
    # 0 is failed normalization, every positive value labels a normalized name.
    emit('policy','chars: u64, pass: u64, name: u64',
        '''if chars < MIN_PASSPHRASE { return 1 }
    let same = if pass != 0 {
        if name != 0 { pass == name } else { false }
    } else { name == 0 }
    if same { 2 } else { 0 }''',
        f'if chars < {count} {{ ret == 1 }} else if pass == name {{ ret == 2 }} else {{ ret == 0 }}','u8')
    emit('ui_check','chars: u64, pass: u64, name: u64',
        '''if chars < MIN_PASSPHRASE { return 1 }
    if pass == 0 { return 0 }
    if name == 0 { return 0 }
    if pass == name { 2 } else { 0 }''',
        f'if chars < {count} {{ ret == 1 }} else if pass != 0 && name != 0 && pass == name {{ ret == 2 }} else {{ ret == 0 }}','u8')
    require(r,'fn seal_body(', 'let pass = passphrase_bytes(passphrase)?', '.encrypt(', '.map_err(|_| Error::Malformed)', 'fn body_of(', 'let k = share.pq.ok_or(Error::Malformed)?;', 'pub fn seal_emergency_code(', 'return Err(Error::BadDeviceId)', 'let mut body = body_of(share)?', 'let out = seal_body(VERSION_WITH_SPARE, &body, Some(spare), passphrase, rng)')
    require(b,'fn seal_body(', 'if !long_enough(pass) { fail .BadPassphrase }', 'random_bytes(mut salt)?', 'random_bytes(mut nonce)?','_ => { fail .Malformed }', 'fn body_of(', 'let .Some(k) = share.pq_scalar() else { fail .Malformed }','pub fn seal_emergency_code(', 'body_of(share, mut body)?', 'seal_body(VERSION_WITH_SPARE, body, spare, passphrase)?')
    guard=between(b[b.index('pub fn seal_emergency_code('):],'    if ', ' { fail .BadDeviceId }')
    require(r,'pub fn seal_emergency_code(', 'if '+guard+' {')
    # At the FFI callsite the successful policy check already implies core length admission.
    emit('code_request','chars: u64, pass: u64, name: u64, id: u8, spare: [u8], pq: bool, encrypted: bool',
        '''let why = policy(chars, pass, name)
    if why != 0 { return why }
    if '''+guard.replace('share.id','id')+''' { return 3 }
    if !pq { return 4 }
    if !encrypted { return 4 }
    0''',
        f'''if chars < {count} {{ ret == 1 }} else if pass == name {{ ret == 2 }}
    else if id != {ia} || spare.len() != {rust_const('SEALED_LEN')} {{ ret == 3 }}
    else if spare[0] != {rust_const('SEALED_FORMAT')} {{ ret == 3 }}
    else if pq && encrypted {{ ret == 0 }} else {{ ret == 4 }}''','u8')
elif group=='opening':
    require(r,'pub fn open_emergency_key(', 'let bytes = parse(text)?', 'let pass = passphrase.trim().as_bytes()', 'let (header, rest) = bytes.split_at(2)', 'rest.split_at(SALT)', 'rest.split_at(NONCE)', 'let aad = [AAD, header].concat()', '.map_err(|_| Error::Decrypt)', 'let len = if header[0] == VERSION || header[0] == VERSION_WITH_SPARE', 'let spare = (body.len() > len).then(|| body[len..].to_vec())', 'opened_of(&body[..len], spare)', 'fn opened_of(', 'if body.len() != BODY && body.len() != OLD_BODY', 'u32::from_be_bytes(body[..4]', 'body[4..52]', 'body[52..84]', 'body.get(84..)', 'tail.iter().any(|b| *b != 0)', 'Some(s.ok_or(Error::Malformed)?)', 'x: x.ok_or(Error::Malformed)?','k: k.ok_or(Error::Malformed)?')
    require(b,'pub fn open_emergency_key(', 'parse(text) else { fail .Malformed }', 'b[18..30]', 'stretch(trim(passphrase), b[2..18], b[1], mut key)', 'text_aad(b[0], b[1])', 'let n = b.len() - HEAD - TAG', 'b[HEAD..b.len()]','_ => { fail .Decrypt }', 'let len = if b[0] == VERSION || b[0] == VERSION_WITH_SPARE { BODY } else { OLD_BODY }', 'if n > len { .Some(body.view_of()[len..n].to_vec()) }', 'opened_of(body.view_of()[0..len], move spare)?', 'fn opened_of(', 'if body.len() != BODY && body.len() != OLD_BODY { fail .Malformed }', 'for b in body[OLD_BODY..body.len()] { any = any | b }', 'let has_root = any != 0','if has_root { root = emergency.shares.ced.scalar(body[84..116])? }','x = emergency.shares.c384.scalar(body[4..52])?', 'k = emergency.shares.c256.scalar(body[52..84])?', 'fail .Malformed')
    require(ffi, 'pub fn open(text: String, passphrase: String)', 'match vulti_core::emergency::open_emergency_key(', 'Err(vulti_core::Error::Decrypt)', 'reason: "wrong passphrase"', 'Err(e) => Err(e.into())')
    require(mac, 'fn emergency_key_open_(', 'if out.len() < mac.held.MADE { return TOO_SMALL }','emergency.open_emergency_key(t, p)?','emergency.Error.Decrypt => mac.key.refused(OTHER, "wrong passphrase", mut out)', 'e => failed(e, mut out)')
    cases=re.findall(r'Some\(&([A-Z_]+)\) => bytes.len\(\) == (.*),',r)
    if len(cases)!=4: raise ValueError(cases)
    rows=[(rust_const(v),sum(map(rust_const,expr.split(' + '))),rust_const('BODY' if v.startswith('VERSION') else 'OLD_BODY')) for v,expr in cases]
    valid=' || '.join(f'(b.len() == {sz} && b[0] == {v})' for v,sz,_ in rows)
    # Number of trailing spare bytes. Both subtraction checks and the
    # version read are checked under the actual admitted shape.
    split=next(x.strip() for x in b.splitlines() if 'let len = if b[0] == VERSION' in x)
    n=next(x.strip() for x in b.splitlines() if 'let n = b.len() - HEAD - TAG' in x)
    emit('spare_bytes','b: [u8]', n+'\n    '+split+'\n    n - len',
        ' '.join(f'if b.len() == {sz} {{ ret == {sz-size-2-rust_const("SALT")-rust_const("NONCE")-16} }} else' for v,sz,size in rows)+' { false }','u64',valid)
    # Each selected index is relative to the actual opened body. The
    # extra code value 4 distinguishes invalid length from an offset.
    guard=between(b[b.index('fn opened_of('):], '    if ', ' { fail .Malformed }')
    emit('body_part','body: [u8], at: u64', f'''if {guard} {{ return 4 }}
    if at < 4 {{ return 0 }}
    if at < 52 {{ return 1 }}
    if at < 84 {{ return 2 }}
    3''',
        f'''if body.len() != {rust_const("BODY")} && body.len() != {rust_const("OLD_BODY")} {{ ret == 4 }}
    else if at < 4 {{ ret == 0 }} else if at < 52 {{ ret == 1 }} else if at < 84 {{ ret == 2 }} else {{ ret == 3 && body.len() == 116 }}''',
        'u8','at < body.len()')
    emit('open_error','parsed: bool, decrypted: bool, root: bool, root_ok: bool, x_ok: bool, k_ok: bool',
        '''if !parsed { return 1 }
    if !decrypted { return 2 }
    if root && !root_ok { return 1 }
    if !x_ok { return 1 }
    if !k_ok { return 1 }
    0''',
        '''if !parsed { ret == 1 } else if !decrypted { ret == 2 }
    else if root && !root_ok { ret == 1 } else if x_ok && k_ok { ret == 0 } else { ret == 1 }''','u8')
    require(r, 'pub fn share_for(&self, own: &KeyShare) -> Result<KeyShare> {\n        let sealed = own.sealed_key.as_deref().ok_or(Error::EpochMismatch)?;', '.map_err(|_| Error::EpochMismatch)?', '.share_for(own)', 'pub fn spare_from(', 'code.spare.as_deref().ok_or(Error::NotAPair)?', 'self.open(sealed).map_err(|_| Error::NotAPair)')
    require(b, 'fn HiddenKey.share_for(', 'own.sealed_key else { fail .EpochMismatch }', 'h.open(sealed)? } catch { _ => { fail .EpochMismatch } }', 'o.share_for(own)?', 'fn HiddenKey.spare_from(', 'code.spare else { fail .NotAPair }', 'h.open(sealed)? } catch { _ => { fail .NotAPair } }')
    emit('hidden_error','spare: bool, present: bool, opens: bool, matches: bool',
        '''if spare {
        if !present { return 4 }
        if !opens { return 4 }
        return 0
    }
    if !present { return 3 }
    if !opens { return 3 }
    if !matches { return 3 }
    0''',
        '''if spare { if present && opens { ret == 0 } else { ret == 4 } }
    else if present && opens && matches { ret == 0 } else { ret == 3 }''','u8')
else: raise ValueError(group)
(pkg/'body.blood').write_text('\n'.join(body)+'\n')
(pkg/'specs/vault_spec.blood').write_text('\n'.join(specs)+'\n')
Path('vault_'+group+'.names').write_text('\n'.join(names)+'\n')
