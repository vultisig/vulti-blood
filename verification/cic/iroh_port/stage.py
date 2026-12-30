"""Extract relay login decisions from the pinned Rust archive and Vulti Blood."""
from pathlib import Path
import hashlib, json, os, re, shutil, sys, tarfile

here = Path(__file__).resolve().parent
root, out = map(Path,sys.argv[1:])
relay = root / 'blood/net/iroh/relay'
archive = 'iroh-relay-1.7.0'
sha = lambda data: hashlib.sha256(data).hexdigest()
cargo = Path(os.environ.get('CARGO_HOME',Path.home()/'.cargo'))
crates = sorted((cargo/'registry/cache').glob('*/'+archive+'.crate'))
crate = Path(os.environ.get('IROH_RELAY_CRATE', crates[0] if crates else archive+'.crate'))
if sha(crate.read_bytes()) != '36c6094088fb626a7019c419a4fff6ee53d99aeab06146d3df173ec2c5e962aa':
    sys.exit('expected original iroh-relay 1.7.0 crate')
with tarfile.open(crate) as tar:
    def read(name):
        return tar.extractfile(archive+'/'+name).read().decode()
    rev = json.loads(read('.cargo_vcs_info.json'))['git']['sha1']
    rust = {p: read('src/'+p+'.rs') for p in ('protos/handshake','protos/common','http','client','client/conn')}
blood = {f.stem: f.read_bytes().decode() for f in sorted(relay.glob('*.blood'))}
manifest = dict(commit=rev, crate_sha256=sha(crate.read_bytes()), rust={p:sha(v.encode()) for p,v in rust.items()}, blood={p:sha(v.encode()) for p,v in blood.items()})
if manifest!=json.loads((here/"pins.json").read_text()): sys.exit("relay source digest mismatch")
def expect(ok):
    if not ok: sys.exit('unexpected relay source shape')
def one(pattern,source):
    match, = re.findall(pattern,source,re.S)
    return match
def block(start,src):
    i = src.index(start)
    return src[i:src.index('\n}',i)+2]
def line(prefix,src):
    item, = [l for l in src.splitlines() if l.startswith(prefix)]
    return item
client, frames = blood['client'], blood['frames']
take = block('priv fn take_message(',client)
read_frame = block('priv fn read_frame(',frames)
login = block('pub(crate) async fn clientside(',rust['protos/handshake'])
allowed = re.findall(r'read_frame\(\s*io,\s*&\[(.*?)\]',login,re.S)
expect(len(allowed)==2 and 'expected_types.contains(&frame_type)' in rust['protos/handshake'])
expect('if tag == ServerChallenge::TAG' in login and 'write_frame(io, client_info).await?' in login)
expect('FrameType::ServerConfirmsAuth =>' in login and 'Ok(confirmation)' in login)
expect('FrameType::ServerDeniesAuth =>' in login and 'Error::ServerDeniedAuth' in login)
expect('handshake::clientside(&mut conn, secret_key, relay_url).await?' in rust['client/conn'])
# Action codes: 1 response, 2 authenticated, 3 denied, 0 protocol failure.
actions={'ServerChallenge':1,'ServerConfirmsAuth':2,'ServerDeniesAuth':3}
def rust_arm(group):
    names = re.findall(r'(\w+)::TAG',group)
    return '\n'.join('        if tag == '+one(r'\b'+name+r' = (\d+),',rust['protos/common'])+' { return '+str(actions[name])+' }' for name in names)
parts=['namespace vproof']
parts.append('fn rust_action(tag: u8, answered: bool) -> u8 {\n    if answered {\n'+rust_arm(allowed[1])+'\n    } else {\n'+rust_arm(allowed[0])+'\n    }\n    0\n}')
arms = re.findall(r'^        (\d+) => (.*?)(?=^        (?:\d+|_) => )',read_frame,re.S|re.M)
cases=[]
for name,effect,code in [('Challenge','push_login(c.id, signature',1),('Confirmed','c.phase = .Up',2),('Denied','Error.Denied',3)]:
    tag, = [n for n,body in arms if '.'+name in body]
    expect(effect in take and '.'+name in take.split('_ if !is_up')[0])
    retry = ''
    if name=='Challenge':
        guard = line('            if answered ',take).strip()
        expect(guard == 'if answered { fail .BadFrame }')
        retry = guard.replace('fail .BadFrame','return 0')+'; '
    cases.append(f'    if tag == {tag} {{ {retry}return {code} }}')
expect('let .Login { version, answered } = c.phase else { fail .BadFrame }' in take)
expect('let .Login { version, .. } = c.phase else { fail .BadFrame }' in take)
expect('if c.phase is .Over { fail .Closed }' in client)
expect('c.phase = .Login { version, answered: false }' in client and 'c.phase = .Over' in block('pub fn Client.receive(',client))
challenge = take.split('.Challenge(challenge) =>')[1].split('.Confirmed =>')[0]
expect(challenge.index('if answered') < challenge.index('c.phase = .Login { version, answered: true }') < challenge.index('c.key.ed25519_sign_bytes'))
expect('let bound: Option<str>' in challenge)
expect('_ if !is_up => fail .BadFrame' in take and 'c.phase = .Over' in client)
parts.append('fn blood_action(tag: u8, answered: bool) -> u8 {\n'+'\n'.join(cases)+'\n    0\n}')
parts += ['@derive(Copy, Eq, Show)',line('pub enum Version ',frames),'@derive(Copy, Eq, Show)',line('priv enum Phase ',client),
          'priv struct Client { priv phase: Phase }',line('pub fn Client.is_up(',client),line('pub const MAX_PACKET:',frames)]
guard = line('    if !(c.phase is .Up) || packet.',client)
parts.append('priv fn send_gate(c: Client, packet: [u8]) -> bool {\n'+guard.replace('packet.is_empty()', 'packet.len == 0').replace('packet.len()', 'packet.len')+'\n    true\n}')
v = one(r'if version is \.V(\d+) \{ \.Some\(c.url.canonical\(\)\) \} else \{ \.None \}',take)
r = one(r'fn binds_relay_url\(self\) -> bool \{\s*self >= Self::V(\d+)',rust['http'])
expect('if !version.binds_relay_url()' in rust['client'] and 'self.url.signature_canonical()' in rust['client'])
for name,domain in [('LOGIN','DOMAIN_SEP_CHALLENGE'),('LOGIN_BOUND','DOMAIN_SEP_CHALLENGE_V3')]:
    expect(one('const '+name+': str = "(.*?)"',frames)==one('const '+domain+': &str = "(.*?)"',rust['protos/handshake']))
parts.append(f'fn same_scope(version: u8) -> bool {{ if version == {v} {{ return version >= {r} }}; version < {r} }}')
traffic = [int(n) for n,_ in arms if n not in ('0','2','3')]
expect(traffic==list(range(6,14)))
parts.append((here/'transition.blood').read_text())
dst=out/'apps/vproof'
for folder in ('specs','proofs'): (dst/folder).mkdir(parents=True,exist_ok=True)
for path in ('package.blood','specs/relay_spec.blood','proofs/relay.proof'):
    shutil.copyfile(here/Path(path).name,dst/path)
(dst/'body.blood').write_text('\n'.join(parts)+'\n')
