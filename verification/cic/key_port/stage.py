"""Pin both emergency modules and lower their admission and restore decisions."""
import hashlib, os, re, shutil, subprocess, sys
from pathlib import Path

root, group = Path(sys.argv[1]), sys.argv[2]
here = Path(__file__).resolve().parent
rev = '3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8'
repo = Path(os.environ.get("VULTI_RUST") or sys.exit("Set VULTI_RUST to a clone of github.com/vultisig/vulti that holds 3f6bfc16"))
if not re.search('^vulti-core = .*rev = "'+rev+'"', (root/'harness/emergency/Cargo.toml').read_text(), re.M):
    raise ValueError("review emergency harness pin")
source = {}
for row in (here/'sources.sha256').read_text().splitlines():
    digest, path = row.split()
    raw = (subprocess.check_output(['git','-C',str(repo),'show',rev+':'+path])
           if path.startswith('crates/') else (root/path).read_bytes())
    if hashlib.sha256(raw).hexdigest() != digest:
        raise ValueError('review source before rebuilding: '+path)
    source[Path(path).suffix] = raw.decode()
b, r = source['.blood'], source['.rs']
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
shutil.copyfile(here/'package.blood', pkg/'package.blood')
body = ['namespace vproof']
specs = ['namespace vproof']
names = []
def emit(name, args, implementation, post, kind='bool'):
    if implementation:
        body.append(f'fn {name}({args}) -> {kind} {{\n    {implementation}\n}}')
    specs.append(f'''priv fn rust_{name}({args}, ret: {kind}) -> bool {{ {post} }}
@derive(Copy)
@verify.Contract(target: {name}, post: rust_{name}, total: true)
priv struct {name.title().replace('_','')}Spec {{}}
''')
    names.append(name+'.verified')

# The Rust constants and the Blood declarations are separate inputs.
body += re.findall(r'^(?:pub )?const \w+: (?:u8|u64) = .*$',b,re.M)
ids = between(r, 'const KEY_IDS: [DeviceId; 2] = [', '];').split(', ')
ia, ib = map(rust_const, ids)
require(b, f'const KEY_IDS: [u8; 2] = [{ia}, {ib}]')
if group=='frames':
    (pkg/'proofs').mkdir()
    shutil.copyfile(here/'header.proof', pkg/'proofs/header.proof')
    require(r, 'fn is_key_id(', 'KEY_IDS.contains(&id)')
    body.append(next(l for l in b.splitlines() if l.startswith('pub fn is_key_id(')))
    emit('is_key_id','id: u8',None,f'ret == (id == {ia} || id == {ib})')
    # Preserve the actual short-circuit load of the first spare byte.
    guard = between(b[b.index('pub fn seal_emergency_code('):], '    if ', ' { fail .BadDeviceId }')
    require(r,'pub fn seal_emergency_code(', 'if '+guard+' {', 'return Err(Error::BadDeviceId)')
    size, fmt = rust_const('SEALED_LEN'),rust_const('SEALED_FORMAT')
    emit('code','id: u8, spare: [u8]', 'if '+guard.replace('share.id','id')+' { return false }\n    true',
         f'if id == {ia} && spare.len() == {size} {{ ret == (spare[0] == {fmt}) }} else {{ !ret }}')
    require(r,'pub fn open(&self, sealed:', '(Some(&SEALED_FORMAT), SEALED_LEN) => SEALED_FORMAT,',
            '(Some(&OLD_SEALED_FORMAT), OLD_SEALED_LEN) => OLD_SEALED_FORMAT,','_ => return Err(Error::Malformed)')
    sealed = between(b[b.index('pub fn HiddenKey.open('):], 'fails { Error } {', '    let nonce:')
    old, oldfmt = rust_const('OLD_SEALED_LEN'),rust_const('OLD_SEALED_FORMAT')
    emit('picture','sealed: [u8]',sealed.replace('fail .Malformed','return false')+'    true',
         f'if sealed.len() == {size} {{ ret == (sealed[0] == {fmt}) }} else if sealed.len() == {old} {{ ret == (sealed[0] == {oldfmt}) }} else {{ !ret }}')
    # After hex decoding, v and work can be arbitrary on a short input.
    cases = re.findall(r'Some\(&(\w+)\) => bytes.len\(\) == (.*),',r)
    if len(cases)!=4: raise ValueError(cases)
    lo, hi = re.search(r'!\((\d+)\.\.=(\d+)\).contains\(&bytes\[1\]\)',r).groups()
    post = 'if out.len() < 2 { !ret } else '
    for ver,expr in cases:
        length = sum(map(rust_const,expr.split(' + ')))
        post += f'if out[0] == {rust_const(ver)} {{ if out.len() == {length} {{ ret == (out[1] >= {lo} && out[1] <= {hi}) }} else {{ !ret }} }} else '
    parser = between(b, '    let v = out[0]\n', '    .Some(out)')
    emit('header','out: [u8]', 'let n = out.len()\n    if n < 2 { return false }\n    let v = out[0]\n'+parser.replace('return .None','return false')+'    true',
         post+'{ !ret }')
elif group=='recover':
    require(r,'pub fn share_for(&self, own:','if self.epoch != own.public.epoch','let id = KEY_IDS',
            '.find(|id|', '.get(id)', '.is_some_and(|v| v.to_projective() == point)',
            '.ok_or(Error::EpochMismatch)?','match (sign, own.sign.as_deref())',
            '(Some(s), Some(root)) =>', '.get(&id)', 'if !matches {', 'return Err(Error::EpochMismatch)',
            'Some(KeyShare {', '_ => None,', '.with_sign(root)')
    require(b,'pub fn OpenedKey.share_for(', 'if o.epoch != own.public.epoch { fail .EpochMismatch }',
            'let id: u8 = 0','for i in KEY_IDS','verification_shares.get(i) is .Some(v) &&',
            'c384.same(emergency.shares.c384.point(v), point)', 'id = i','break',
            'if id == 0 { fail .EpochMismatch }','if o.has_root && own.has_root()',
            'public.verification_shares.get(id)', '.None => false', 'if !matches', 'fail .EpochMismatch',
            'KeyShare.from_parts(id, o.root', '.Some(o.k), move sign')
    emit('select_id','epoch: u32, own: u32, four: bool, five: bool',
         '''if epoch != own { return 0 }
    let id: u8 = 0
    if four { id = EMERGENCY_ID } else if five { id = SPARE_ID }
    if id == 0 { return 0 }
    id''',f'if epoch == own {{ if four {{ ret == {ia} }} else if five {{ ret == {ib} }} else {{ ret == 0 }} }} else {{ ret == 0 }}','u8')
    emit('signing','sign: bool, own: bool, agrees: bool',
         '''if sign && own {
        if !agrees { return 0 }
        return 2
    }
    1''','if sign && own { if agrees { ret == 2 } else { ret == 0 } } else { ret == 1 }','u8')
    require(r,'pub fn restore_pair(', 'if a.epoch != b.epoch', 'Err(Error::NotAPair)',
            'for (ia, ib) in [(EMERGENCY_ID, SPARE_ID), (SPARE_ID, EMERGENCY_ID)]',
            'if at(0)? != C::point(group_public)', 'continue;', '(1, C::public(at(1)?)?)',
            '(ia, C::public(pa)?)','(ib, C::public(pb)?)','return Ok(if ia == EMERGENCY_ID',
            '(ka, kb)','(kb, ka)','Err(Error::OtherVault)')
    require(b,'pub fn restore_pair(', 'if a.epoch != b.epoch { fail .NotAPair }', 'for turn in 0..2',
            'if turn == 0 { (EMERGENCY_ID, SPARE_ID) } else { (SPARE_ID, EMERGENCY_ID) }',
            'same(joined(pa, pb, 0, ia, ib), emergency.shares.c384.point(group_public)) { continue }',
            'public(joined(pa, pb, 1, ia, ib))?', 'public(pa)?','public(pb)?','fail .BadPoint',
            'return if ia == EMERGENCY_ID { Pair { four: move ka, five: move kb } } else { Pair { four: move kb, five: move ka } }',
            'fail .OtherVault')
    emit('restore','a: u32, b: u32, ab: bool, ba: bool, ab_valid: bool, ba_valid: bool',
         '''if a != b { return 1 }
    if ab {
        if !ab_valid { return 3 }
        return EMERGENCY_ID
    }
    if ba {
        if !ba_valid { return 3 }
        return SPARE_ID
    }
    2''',f'if a != b {{ ret == 1 }} else if ab {{ if ab_valid {{ ret == {ia} }} else {{ ret == 3 }} }} else if ba {{ if ba_valid {{ ret == {ib} }} else {{ ret == 3 }} }} else {{ ret == 2 }}','u8')
    require(r,'pub fn open(&self, sealed:', 'for id in KEY_IDS', 'Self::aad(id, format)', 'if let Ok(mut body)',
            'let opened = opened_of(&body, None)', 'return opened;', 'Err(Error::Decrypt)')
    require(b,'pub fn HiddenKey.open(', 'for id in KEY_IDS', 'sealed_aad(id, sealed[0])', 'if ok { return opened_of(body.view_of(), .None)? }', 'fail .Decrypt')
    emit('open_id','four: bool, five: bool, body4: bool, body5: bool',
         '''if four { return if body4 { EMERGENCY_ID } else { 1 } }
    if five { return if body5 { SPARE_ID } else { 1 } }
    0''',f'if four {{ if body4 {{ ret == {ia} }} else {{ ret == 1 }} }} else if five {{ if body5 {{ ret == {ib} }} else {{ ret == 1 }} }} else {{ ret == 0 }}','u8')
else: raise ValueError(group)
(pkg/'body.blood').write_text('\n'.join(body)+'\n')
(pkg/'specs/key_spec.blood').write_text('\n'.join(specs)+'\n')
Path('key_'+group+'.names').write_text('\n'.join(names)+'\n')
