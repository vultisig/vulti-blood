from pathlib import Path
import json
reference=json.loads((Path(__file__).resolve().parents[2]/"reference/vulti.json").read_text())["post"]
import sys,shutil
src,out=map(Path,sys.argv[1:])
src=src/'blood'
pkg=out/'apps/vproof'
spec=pkg/'specs'
spec.mkdir(parents=True)
shutil.copyfile(Path(__file__).resolve().parent.parent/'time/package.blood',pkg/'package.blood')
body=['namespace vproof']
def take(file, start):
    lines=(src/file).read_text().splitlines()
    idx,=[i for i,x in enumerate(lines) if x.startswith(start)]
    end=lines.index('}',idx) if lines[idx].endswith('{') else idx
    body.append('\n'.join(lines[idx:end+1]).replace('quick.entry.Totp','Totp').replace('quick.entry.Entry','Entry'))
def law(name,args,post,pre=''):
    tag=name.replace('.','_')
    stmt=f'priv fn pre_{tag}({args}) -> bool {{ {pre} }}' if pre else ''
    attr=f'pre: pre_{tag}, ' if pre else ''
    kind='u64' if name=='padded_room' else 'bool'
    (spec/(tag+'_spec.blood')).write_text(f'''namespace vproof
{stmt}
priv fn post_{tag}({args}, ret: {kind}) -> bool {{ {post} }}
@derive(Copy)
@verify.Contract(target: {name}, {attr}post: post_{tag}, total: true)
priv struct {tag.title().replace('_','')}Spec {{}}
''')
take('quick/quick.blood','const BUCKET:')
take('quick/quick.blood','fn padded_room(')
law('padded_room','json: u64','ret == 256 * (1 + (json + 3) / 256)','json <= 4294967295')
take('sync/packed.blood','struct Packed {')
take('sync/packed.blood','fn Packed.is_at_end(')
law('Packed.is_at_end','p: Packed','ret == (p.b.len() == p.at)')
fields=(src/'quick/entry.blood').read_text().split('pub struct Totp {',1)[1].split('}',1)[0].splitlines()
if not {'piece: u8','alone: bool'} <= {f.strip() for f in fields}:
    raise ValueError('Totp projection changed')
body.append('struct Totp { piece: u8, alone: bool }')
take('quick/quick.blood','fn may_hold(')
law('may_hold','t: Option<Totp>',reference['may_hold'])
(pkg/'body.blood').write_text('\n'.join(body)+'\n')
