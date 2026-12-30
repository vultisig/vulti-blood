"""Extract the selected pure definitions, retaining the source except namespace qualification."""
from pathlib import Path
import sys

root, out = map(Path,sys.argv[1:3])
group=sys.argv[3]
pkg=out/'apps/vproof'
specs=pkg/'specs'
specs.mkdir(parents=True,exist_ok=True)
(pkg/'package.blood').write_text('''Package {
    name: "vproof"
    caps: []
    test_deps: [Dep { name: "verify" }]
    batches: [
        Batch { name: "vproof", include: ["apps/vproof/body.blood"] }
        Batch { name: "specs", marks: [.Test, .Leaf], include: ["apps/vproof/specs/*_spec.blood"] }
    ]
}
''')
body=['namespace vproof']
def take(file,*prefixes):
    lines=(root/file).read_text().splitlines()
    for prefix in prefixes:
        idx,=[i for i,x in enumerate(lines) if x.startswith(prefix)]
        line=lines[idx]
        if line.endswith('{'):
            while lines[idx]!='}':
                idx+=1
                line+='\n'+lines[idx]
        body.append(line)
def contract(name,args,ret,post,pre=''):
    target=name
    name=name.replace('.','_')
    attr=f'pre: {name}_pre, ' if pre else ''
    cond=f'priv fn {name}_pre({args}) -> bool {{ {pre} }}' if pre else ''
    (specs/(name+'_spec.blood')).write_text(f'''namespace vproof
{cond}
priv fn {name}_post({args}, ret: {ret}) -> bool {{ {post} }}
@derive(Copy)
@verify.Contract(target: {target}, {attr}post: {name}_post, total: true)
priv struct {name.title().replace('_','')}Spec {{}}
''')
if group=='policy':
    take('blood/vault/session.blood','fn is_cosigner(')
    contract('is_cosigner','id: u8','bool','ret == (id > 5 && id < 16)')
    take('mac/blood-ffi/sharing.blood','fn later(')
    contract('later','a: u64, x: bool, b: u64, y: bool','bool','if a == b { ret == (x && !y) } else { ret == (b < a) }')
    take('blood/vault/labels.blood','fn is_control(')
    contract('is_control','c: u32','bool','ret == !(c >= 160 || (c > 31 && c <= 126))')
    take('blood/quick/sites.blood','fn inked(')
    contract('inked','b: u8','bool','ret == (b >= 33 && b <= 126)')
elif group=='projected':
    # These are field projections of app types, never the complete app structures.
    base=root/'blood/ui_app'
    for file,fields in {
        'state':['open: app.session.Open'],
        'core/session':['stored: app.stored.Stored','unlocked: u64 = 0'],
        'core/stored':['decoy: bool = false'],
        'core/device':['strict: bool = false, mine: bool = false, kept: bool = false'],
    }.items():
        for field in fields:
            assert field in (base/(file+'.blood')).read_text()
    body.extend(['struct Stored { decoy: bool }','struct Open { stored: Stored, unlocked: u64 }',
                 'struct App { open: Open }','struct Soft { strict: bool, mine: bool, kept: bool }',
                 'struct Entry { deleted: bool, retired_at: u64 }'])
    take('blood/ui_app/core/session.blood','pub fn Open.there(')
    contract('Open.there','o: Open','bool','ret == (o.unlocked > 0)')
    take('blood/ui_app/core/auto.blood','fn opened(')
    body[-1]=body[-1].replace('app.App','App')
    contract('opened','s: App','bool','if ret { s.open.unlocked > 0 && s.open.stored.decoy == false } else { !(s.open.unlocked > 0) || s.open.stored.decoy == true }')
    take('blood/ui_app/core/device.blood','fn Soft.may(')
    contract('Soft.may','s: Soft','bool','if ret { s.strict == false || s.mine == true || s.kept == true } else { s.strict == true && s.mine == false && s.kept == false }')
    for module,path in [('vault','labels'),('quick','build'),('passkey','passkey'),('device','device')]:
        entry=(root/'blood'/module/'entry.blood').read_text()
        assert 'deleted: bool = false' in entry and 'retired_at: u64 = 0' in entry
        take('blood/'+module+'/'+path+'.blood',('pub ' if module in ['vault','device'] else '')+'fn is_live(')
        line=body.pop().replace(module+'.entry.Entry','Entry').removeprefix('pub ')
        if module=='vault':
            original=line
        assert line==original
    body.append(original)
    contract('is_live','e: Entry','bool','if ret { e.deleted == false && e.retired_at == 0 } else { e.deleted == true || e.retired_at > 0 }')
elif group=='keytags':
    take('blood/keys/keys.blood','@derive(Copy, Eq, Show) pub enum Error','pub fn Error.tag(')
    contract('Error.tag','e: Error','u8','ret >= 1 && ret <= 7')
elif group=='backup':
    take('blood/actlog/error.blood','@derive(Copy, Eq, Show) pub enum Error')
    take('blood/actlog/backup.blood','pub const MAX_HEADER:', 'pub const MAX_PUBLIC:', 'pub fn lengths(')
    body[-1]=body[-1].replace('actlog.Error','Error')
    contract('lengths','public: u64, sealed: u64','Result<(u32, u32), Error>','''let ok = public < 4097 && sealed > 63 && sealed < 268435457
    match ret {
        .Ok(p) => ok && p.0.to_u64() == public && p.1.to_u64() == public + sealed + 4
        .Err(e) => !ok && (e is .Malformed)
    }''')
elif group=='wide':
    take('blood/cosign/cosign.blood','pub const FIRST:', 'pub const LAST:', 'pub fn is_cosigner(')
    take('blood/ui_app/core/cosigners.blood','fn valid_id(')
    body[-1]=body[-1].replace('cosign.is_cosigner','is_cosigner')
    contract('is_cosigner','id: u8','bool','ret == (id > 5 && id < 16)')
    contract('valid_id','id: u64','bool','ret == (id > 5 && id < 16)')
else:
    raise ValueError(group)
(pkg/'body.blood').write_text('\n'.join(body)+'\n')
