"""Check pinned Swift and Blood files and project paired decisions to pCIC."""
import hashlib, os, re, subprocess, shutil, sys
from pathlib import Path
root, group = Path(sys.argv[1]), sys.argv[2]
here = Path(__file__).resolve().parent
rev = '3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8'
repo = Path(os.environ.get("VULTI_RUST") or sys.exit("Set VULTI_RUST to a clone of github.com/vultisig/vulti that holds 3f6bfc16"))
for package in ('vault',):
    if not re.search('^vulti-core = .*rev = "'+rev+'"', (root/f'harness-{package}/Cargo.toml').read_text(), re.M):
        raise ValueError(package)
original='11be36880d641294fcc551c5f0a9710c4d901ddf'
if ('rev = "'+original+'"') not in (root/'harness-vaults/Cargo.toml').read_text():
    raise ValueError('Review vaults pin')
files = {}
for row in (here/'sources.sha256').read_text().splitlines():
    digest, path = row.split()
    raw = (subprocess.check_output(['git','-C',str(repo),'show',rev+':'+path])
           if path.startswith(('apple/', 'crates/')) else (root/path).read_bytes())
    if hashlib.sha256(raw).hexdigest() != digest:
        raise ValueError('Review source before rebuilding: '+path)
    if path.startswith('crates/') and subprocess.check_output(['git','-C',str(repo),'show',original+':'+path]) != raw:
        raise ValueError('Rust vault slot references diverged')
    files[Path(path).name] = raw.decode()
def sequence(file, *steps):
    src = files[file]
    pos = 0
    for line in steps:
        pos = src.index(line,pos)+len(line)

pkg = Path('apps/vproof')
(pkg/'specs').mkdir(parents=True)
shutil.copyfile(here.parent/'vaultlife/package.blood', pkg/'package.blood')
body = ['namespace vproof']
specs = ['namespace vproof']
names = []
def emit(name, args, implementation, post, kind='u64', pre='true'):
    decl = args if ':' in args else ', '.join(x+': u64' for x in args.split())
    body.append(f'fn {name}({decl}) -> {kind} {{\n    {implementation}\n}}\n')
    specs.append(f'''priv fn pre_{name}({decl}) -> bool {{ {pre} }}
priv fn post_{name}({decl}, ret: {kind}) -> bool {{ {post} }}
@derive(Copy)
@verify.Contract(target: {name}, pre: pre_{name}, post: post_{name}, total: true)
priv struct {name.title().replace('_','')}Spec {{}}
''')
    names.append(name+'.verified')
def pair(name,args,swift,blood,post,bpost=None,relation='ret',pre='true',ref='swift_'):
    emit(ref+name,args,swift,post,pre=pre)
    emit('blood_'+name,args,blood,bpost or post,pre=pre)
    passed=', '.join(args.split())
    emit('same_'+name,args,f'let x = {ref}{name}({passed})\n    let y = blood_{name}({passed})\n    x == y',relation,'bool',pre)

def expression(file,start,end,replace):
    s=files[file]
    if s.count(start)!=1: raise ValueError(start)
    x=s.split(start,1)[1].split(end,1)[0]
    for atom,value in replace:
        if x.count(atom)!=1: raise ValueError(atom)
        x=x.replace(atom,value)
    return x

rust='vaults.rs'
mac='slots.blood'
app='stored.blood'
core='vaults.blood'
swift='Storage.swift'
sequence(rust,'const BUCKET: usize = 4096;','const NONCE_LEN: usize = 24;', 'const AEAD_TAG: usize = 16;', 'pub fn seal(', 'let len = u32::try_from(plaintext.len()).map_err(|_| Error::Malformed)?;', 'Vec::with_capacity((plaintext.len() + 4).div_ceil(BUCKET) * BUCKET)', 'padded.extend_from_slice(&len.to_be_bytes());', 'padded.extend_from_slice(plaintext);', 'padded.resize(padded.len().div_ceil(BUCKET) * BUCKET, 0);', 'aad: self.tag.as_bytes()', 'let mut out = nonce.to_vec();','out.extend(sealed.map_err(|_| Error::Malformed)?);', 'pub fn open(&self, blob:', 'if blob.len() < NONCE_LEN + AEAD_TAG {','return Err(Error::Malformed);','blob.split_at(NONCE_LEN)','aad: self.tag.as_bytes()', '.map_err(|_| Error::Decrypt)?','let len = u32::from_be_bytes(padded.get(..4)?.try_into().ok()?) as usize;', 'padded.get(4..4usize.checked_add(len)?)', 'out.ok_or(Error::Malformed)')
sequence(mac,'const BUCKET: u64 = 4096','const OVER: u64 = xchacha.OVERHEAD','fn seal_parts(', 'let text = std.enc.base64_encoded_len(log.len(), .Standard)', 'let long = before.len() + text + after.len()', 'if long > 4294967295 { return mac.key.refused(MALFORMED', 'let n = (long + 4 + BUCKET - 1) / BUCKET * BUCKET','let all = 5 + OVER + n','if out.len() < all { return TOO_SMALL }', 'if all > 2147483647 { return NONE }', 'std.bytes.store_u32_be_slice(mut to, 0, long.to_u32())', 'let at = 4 + before.len()', 'to[4..at]', 'to[at..(at + text)]', 'to[(at + text)..(4 + long)]', 'xchacha.seal(key, nonce, tag, padded, mut out[5..all])?', 'fn slot_open_(', 'if sealed.len() < OVER { return mac.key.refused(MALFORMED', 'let room = sealed.len() - OVER','if out.len() + BUCKET + 4 < 5 + room { return TOO_SMALL }', 'xchacha.open(key, tag, sealed, mut padded.slice_mut(0, room))?', 'if !opened { return mac.key.refused(OTHER, "decryption failed"', 'if r.u32_be() is .Some(len)', 'if r.take(len.to_u64()) is .Some(plain) { return good(plain, mut out) }')
sequence(core,'const BUCKET: u64 = 4096','pub fn sealed_len(', 'if plain.len() > 4294967295', 'padded.push_u32_be(plain.len().to_u32())', 'padded.push_bytes(plain)', 'padded.resize(n, 0)', 'key.seal(tag, padded, mut out)?')
sequence('xchacha.blood','pub const OVERHEAD: u64 = 40')
sequence('cryp.blood','pub const XCHACHA_OVERHEAD: u64 = 40')
body.extend(['const BUCKET: u64 = 4096', 'const OVER: u64 = 40'])
def line(path,start):
    s, = [x.strip() for x in files[path].splitlines() if x.strip().startswith(start)]
    return s
if group=='layout':
    # Rust div_ceil as floor((n+3)/4096)+1. Bound equivalent to taking
    # the least multiple above the length-prefixed payload.
    source=line(core,'pub fn sealed_len(').split('{ ',1)[1].split(' }')[0].replace('vaults.cryp.XCHACHA_OVERHEAD','OVER')
    emit('sealed_len','n',source,'ret == ((n + 3) / 4096 + 1) * 4096 + 40 && ret >= n + 44 && ret <= n + 4139',pre='n <= 4294967295')
    raw=line(mac,'let n = (long + 4')+'\n    '+line(mac,'let all = 5 + OVER')+'\n    all'
    emit('ffi_size','long',raw,'ret == ((long + 3) / 4096 + 1) * 4096 + 45 && ret >= long + 49 && ret <= long + 4144',pre='long <= 4294967295')
    emit('same_bytes','n','ffi_size(n) == sealed_len(n) + 5','ret','bool','n <= 4294967295')
    sequence(app,'app.call.bytes(blob.len() + 64, |mut out| mac.slots.vb_mac_vault_slot_open(', 'app.call.checked(all.len() + 4 * ((log.len() + 2) / 3) + 8192, |mut out| mac.slots.vb_mac_vault_slot_seal_log(')
    emit('write_room','long','let all = ffi_size(long)\n    long + 8192 >= all','ret','bool','long <= 4294967295')
    emit('fits_result','long','let all = ffi_size(long)\n    if all > 2147483647 { return false }\n    true',
        'if long <= 2147479548 { ret } else { !ret }','bool','long <= 4294967295')
    emit('parts','before text after',
        '''let long = before + text + after
    let n = (long + 4 + BUCKET - 1) / BUCKET * BUCKET
    let at = 4 + before
    at <= at + text && at + text <= 4 + long && 4 + long <= n''',
        'ret','bool','before <= 4294967295 && text <= 4294967295 && after <= 4294967295')
elif group=='filler':
    sequence(rust,'pub fn decoy(', 'let mut tag = [0u8; 32];', 'let buckets = match rng.next_u32() % 8 {', '0..=3 => 1 + rng.next_u32() % 2,','4..=6 => 3 + rng.next_u32() % 6,','_ => 9 + rng.next_u32() % 24,','NONCE_LEN + buckets * BUCKET + AEAD_TAG','(hex::encode(tag), blob)')
    sequence(mac,'const TAG: u64 = 64','const MOST_BUCKETS: u64 = 32', 'if out.len() < 8 + TAG + MOST_BUCKETS * BUCKET + OVER { return TOO_SMALL }','fn decoy_slot(', 'let kind = random_u32()? % 8','let more = random_u32()?', 'let buckets = if kind <= 3', 'let n = buckets.to_u64() * BUCKET + OVER','store_u32_le_slice(mut out, 0, 64)', 'for i in 0..32','out[4 + 2 * i]', 'out[5 + 2 * i]', 'store_u32_le_slice(mut out, 68, n.to_u32())','mut out[72..(72 + n)]','(72 + n).to_i32()')
    sequence(app,'fn filler(', 'app.call.answer(8 + 64 + 33 * 4096,', 'vb_mac_decoy_vault_slot(mut out)')
    # Extract both production size decisions for every pair of random draws.
    impl=expression(mac,'    key_shares.fill_bytes(mut tag)?\n    let kind = ','\n    std.bytes.store_u32_le_slice(mut out, 0, 64)',[])
    impl='let kind = '+impl.replace('random_u32()?','first',1).replace('let more = random_u32()?','let more = second')+'\n    n'
    reference='if first % 8 <= 3 { ret == 24 + (1 + second % 2) * 4096 + 16 } else if first % 8 <= 6 { ret == 24 + (3 + second % 6) * 4096 + 16 } else { ret == 24 + (9 + second % 24) * 4096 + 16 }'
    emit('decoy_size','first: u32, second: u32',impl,'ret >= 4136 && ret <= 131112 && ('+reference+')')
    emit('tag_pair','i','let first = 4 + 2 * i\n    let last = 5 + 2 * i\n    first >= 4 && last == first + 1 && last < 68','ret','bool','i < 32')
    emit('frame_room','first: u32, second: u32',
        '''let n = decoy_size(first, second)
    let room = 8 + 64 + 33 * 4096
    72 + n <= room && 72 + n <= 2147483647''','ret','bool')
elif group=='read':
    sequence('xchacha.blood','pub fn open(', 'if sealed.len() < OVERHEAD { fail .Malformed }','let n = sealed.len() - OVERHEAD','split(key, sealed[0..24], mut subkey, mut nonce12)','std.crypto.chacha20_poly1305_open_into(subkey, nonce12, aad, sealed[24..sealed.len()]', 'std.mem.volatile_zero(mut out)', 'fail .Decrypt')
    sequence(mac,'pub fn good(', 'if out.len() < 5 + x.len() { return TOO_SMALL }', 'std.bytes.store_u32_le_slice(mut out, 1, x.len().to_u32())','5 + x.len().to_i32()')
    sequence(app,'fn opened_of(', 'app.call.bytes(blob.len() + 64, |mut out| mac.slots.vb_mac_vault_slot_open(slot, blob, mut out))?')
    # Project the two slot-open branches onto the common logical result.
    # Above the ABI return-size limit, positive lengths need another bound.
    guard = line(mac,'if sealed.len() < OVER').split(' { return')[0]+' { return 1 }'
    check = line(mac,'if out.len() + BUCKET').replace('return TOO_SMALL','return 2')
    emit('read_guard','sealed: [u8], out: [u8]',
         '\n    '.join([guard,line(mac,'let room = sealed.len() - OVER'),check,'0']),
         'if sealed.len() < 40 { ret == 1 } else if sealed.len() > out.len() + 4135 { ret == 2 } else { ret == 0 }',
         pre='out.len() <= 2147483647')
    emit('read_room','wire',
        '''if wire < OVER { return true }
    let room = wire - OVER
    let available = wire + 64
    if available + BUCKET + 4 < 5 + room { return false }
    available >= 5 + room''','ret','bool','wire <= 2147483647')
    pair('opened','wire auth declared',
        '''if wire < 24 + 16 { return 1 }
    if auth == 0 { return 2 }
    if 4 + declared > wire - 24 - 16 { return 1 }
    0''',
        '''if wire < OVER { return 1 }
    let room = wire - OVER
    if auth == 0 { return 2 }
    if room < 4 { return 1 }
    if declared > room - 4 { return 1 }
    0''',
        'if wire < 40 { ret == 1 } else if auth == 0 { ret == 2 } else if declared + 44 > wire { ret == 1 } else { ret == 0 }',
        pre='wire <= 2147483647 && declared <= 4294967295',ref='rust_')
elif group=='init':
    sequence(swift,'private func prepare() throws {', 'guard !fm.fileExists(atPath: slotsURL.path) else { return }','let tmp = dir.appendingPathComponent(', 'try fm.createDirectory(at: tmp,', 'for _ in 0..<Int.random(in: 5...11) { try writeDecoy(in: tmp) }', 'try fm.moveItem(at: tmp, to: slotsURL)', 'func writeDecoy(in folder:', 'let d = decoyVaultSlot()', 'try d.blob.write(to: folder.appendingPathComponent(d.tag), options: .atomic)')
    sequence(app,'fn prepare()', 'let present = (app.device.Disk.checked_names("slots") ?? { fail unread() }).len()', 'if present >= 5 { return }','for _ in present..5 + (n[0] % 7).to_u64() { filler()? }', 'fn filler()', 'if !app.device.Disk.write("slots/$tag", blob) { fail unwritten() }','fn write_held(', 'prepare()?', 'if !round(new) { fail unwritten() }')
    # Since c2df6465 Blood refuses where the slots cannot be listed; `present` here is a count that was read.
    count=expression(app,'for _ in present..',' { filler()? }',[('n[0]','draw')])
    emit('target','draw: u8',count,'ret >= 5 && ret <= 11')
    valid='target >= 5 && target <= 11 && prefix <= target'
    pair('visible','prefix target',
         'if prefix < target { return 0 }\n    target',
         'if prefix == 0 { return 0 }\n    prefix',
         'if prefix == target { ret == target } else { ret == 0 }',
         'if prefix == 0 { ret == 0 } else { ret == prefix }',
         'if prefix == target { ret } else if prefix == 0 { ret } else { !ret }',valid)
    guard=line(app,'if present >= 5').replace('return }','return present }')
    emit('retry','present wanted',guard+'\n    let remaining = wanted - present\n    present + remaining',
        'if present >= 5 { ret == present } else { ret == wanted }',pre='wanted >= 5 && wanted <= 11')
    emit('recover','prefix: u64, draw: u8',
         '''let wanted = target(draw)
    retry(prefix, wanted)''',
         'ret >= 5 && ret <= 11 && ret >= prefix',pre='prefix < 11')
    emit('early','prefix: u64, draw: u8',
         '''let wanted = target(draw)
    retry(prefix, wanted) == wanted''','ret','bool','prefix < 5')
    (pkg/'proofs').mkdir()
    shutil.copyfile(here/'init.proof',pkg/'proofs/init.proof')
    names.append('retry.persistent')
else: raise ValueError(group)
(pkg/'body.blood').write_text('\n'.join(body))
(pkg/'specs/store_spec.blood').write_text('\n'.join(specs))
Path('store_'+group+'.names').write_text('\n'.join(names)+'\n')
