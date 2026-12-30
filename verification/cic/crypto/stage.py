"""Stage unchanged Vulti function bodies. See README for the check_id type projection."""
from pathlib import Path
import sys
import re

root, work = map(Path, sys.argv[1:3])
pkg = work / "apps" / "vproof"
specs = pkg / "specs"
specs.mkdir(parents=True, exist_ok=True)
(pkg / "package.blood").write_text('''Package {
    name: "vproof"
    caps: []
    test_deps: [Dep { name: "verify" }]
    batches: [
        Batch { name: "vproof", include: ["apps/vproof/body.blood"] }
        Batch { name: "specs", marks: [.Test, .Leaf], include: ["apps/vproof/specs/*_spec.blood"] }
    ]
}
''')

contracts = {
    "capital": ("emergency/emergency", "n <= 15", "if n <= 9 { ret == n + 48 } else { ret == n + 55 }"),
    "is_control": ("sshroot/ssh", "", "ret == (c <= 31 || (c > 126 && c <= 159))"),
    "bits_of": ("totp/totp", "", "if l > 64 && l < 91 { ret == l - 65 } else if l > 49 && l < 56 { ret == l - 50 + 26 } else { ret == 255 }"),
}

body = ["namespace vproof"]
for name, (file, pre, post) in contracts.items():
    source = (root / 'blood' / (file+'.blood')).read_text()
    line, = [s for s in source.splitlines() if s.startswith("fn " + name + "(")]
    decl = line if line.endswith("}") else source[source.index(line):source.index("\n}",source.index(line))+2]
    body.append(decl)
    args, result = re.match(r"fn \w+\((.*)\) -> (\w+) ",line).groups()
    constrain = f'priv fn {name}_pre({args}) -> bool {{ {pre} }}' if pre else ''
    attr = f'pre: {name}_pre, ' if pre else ''
    (specs/(name+'_spec.blood')).write_text(f'''namespace vproof
{constrain}
priv fn {name}_post({args}, ret: {result}) -> bool {{ {post} }}
@derive(Copy)
@verify.Contract(target: {name}, {attr}post: {name}_post, total: true)
priv struct {name.title().replace('_','')}Spec {{}}
''')

def exact(module,prefix):
    txt=(root/'blood'/(module+'.blood')).read_text()
    start=txt.index('\n'+prefix)+1
    return txt[start:txt.index('\n}',start)+2]

pair = 'pairing/pairing'
enum = '@derive(Copy, Eq, Show) pub enum '
body.extend([exact(pair, enum+'Purpose '),exact(pair,enum+'Error '),
             exact(pair,'pub fn Purpose.to_u8('),exact(pair,'pub fn Purpose.from_u8('),
             exact('passkey/passkey',enum+'Error ').replace('enum Error ', 'enum PasskeyError '),
             exact('passkey/passkey','fn check_hash(').replace('fails { Error }','fails { PasskeyError }'),
             exact('sshroot/error',enum+'Error ').replace('enum Error ', 'enum SshError '),
             exact('sshroot/root','fn ident(').replace('sshroot.Error','SshError')])

def add(name,args,post):
    key = name.replace('.','_')
    (specs/(key+'_spec.blood')).write_text(f'''namespace vproof
priv fn {key}_post({args}) -> bool {{ {post} }}
@derive(Copy)
@verify.Contract(target: {name}, post: {key}_post, total: true)
priv struct {key.title().replace('_','')}Spec {{}}
''')

cases = '.Pair => ret == 1, .Unlock => ret == 2, .Reshare => ret == 3, .Share => ret == 4, .Sync => ret == 5, .Cosign => ret == 6'
add('Purpose.to_u8','p: Purpose, ret: u8','match p { '+cases+' }')
add('Purpose.from_u8','v: u8, ret: Result<Purpose, Error>','match ret { .Ok(p) => match p { '+cases.replace('ret ==','v ==')+' }, .Err(e) => match e { .Malformed => v != 1 && v != 2 && v != 3 && v != 4 && v != 5 && v != 6, _ => false } }')
add('check_hash','h: [u8], ret: Result<(), PasskeyError>', 'match ret { .Ok(_) => h.len() == 32, .Err(e) => match e { .BadPasskey => h.len() != 32, _ => false } }')
add('ident','id: u8, ret: Result<u16, SshError>','match ret { .Ok(n) => id > 0 && n == id.to_u16(), .Err(e) => match e { .BadDeviceId => id == 0, _ => false } }')
def line(file,prefix):
    line, = [s for s in (root / 'blood' / (file+'.blood')).read_text().splitlines() if s.startswith(prefix)]
    return line
body.extend(['@derive(Copy, Eq, Show)',exact('ui_keys/move','pub enum Move '),line('ui_keys/move','pub fn Move.uses_new(')])
add('Move.uses_new','m: Move, ret: bool', 'match m { .Done => ret, .OldLeft { .. } => ret, .Stays { .. } => !ret }')
# The compiler cannot lower a complete Vec-bearing passkey record.
# Bind the one field whose length is read to a borrowed byte slice.
if 'credential_id: Vec<u8>' not in exact('passkey/entry','@derive(Eq) pub struct Passkey '):
    raise ValueError('Review the passkey projection before continuing')
body.extend([exact('passkey/passkey','fn check_id(').replace('passkey.entry.Passkey','Passkey').replace('fails { Error }','fails { PasskeyError }'),line('passkey/passkey','const MAX_CREDENTIAL_ID:'),'pub struct Passkey { credential_id: [u8] }'])
add('check_id','p: Passkey, ret: Result<(), PasskeyError>', 'match ret { .Ok(_) => p.credential_id.len() > 0 && p.credential_id.len() <= 1023, .Err(e) => match e { .BadPasskey => p.credential_id.len() == 0 || p.credential_id.len() > 1023, _ => false } }')
(pkg/'body.blood').write_text('\n'.join(body)+'\n')
