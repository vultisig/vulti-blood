"""Source projections and a separate per-slot crash semantics."""
from pathlib import Path
import sys,shutil
src,out=map(Path,sys.argv[1:])
base=src/'blood/ui_app/core'
dst=out/'apps/vproof'
spec=dst/'specs'
spec.mkdir(parents=True)
shutil.copyfile(Path(__file__).resolve().parents[1]/'time/package.blood',dst/'package.blood')
stored=(base/'stored.blood').read_text()
device=(base/'device.blood').read_text()
def one(text,prefix):
    line,=[s.strip() for s in text.splitlines() if s.strip().startswith(prefix)]
    return line
def inside(text,a,b):
    if text.count(a)!=1: raise ValueError(a)
    return text.split(a,1)[1].split(b,1)[0]
body=['namespace vproof']
def check(name,args,impl,post,ret='bool'):
    body.append('fn '+name+'('+args+') -> '+ret+' {\n    '+impl+'\n}')
    (spec/(name+'_spec.blood')).write_text(f'''namespace vproof
priv fn post_{name}({args}, ret: {ret}) -> bool {{ {post} }}
@derive(Copy)
@verify.Contract(target: {name}, post: post_{name}, total: true)
priv struct {name.title().replace('_','')}Spec {{}}
''')
again=one(device,'pub fn again(').split('needs { Disk } { ')[1][:-2]
check('saved', 'soon: Option<bool>, fallback: bool',
    again.replace('Disk.soon(name, bytes)','soon').replace('Disk.write(name, bytes)','fallback'),
    'match soon { .Some(b) => ret == b, .None => ret == fallback }')
newer=one(stored,'let later = there.epoch()').split(' = ',1)[1]
check('prefer_disk','disk: u32, local: u32, same: bool',
    newer.replace('there.epoch()?','disk').replace('s.epoch()?','local').replace('blob_of_vault(there.vault)? == blob_of_vault(s.vault)?','same'),
    'ret == (same && local < disk)')
rename=one(device,'let moved = done &&').split(' = ',1)[1]
check('installed','done: bool, renamed: bool',
    rename.replace('(try { std.os.rename(temp, path)?; true } catch { _ => false })','renamed'),
    'ret == (renamed && done)')
# Fold the source's failure accumulator over an arbitrary prefix and one
# more changed slot. No other branch writes good in round.
code=inside(stored,'fn round(new: [Sealed])','\n}')
if code.count('good =')!=3 or 'let good = true' not in code or not code.endswith('    good'):
    raise ValueError('review round accumulator')
slot='if !'+inside(code,'own = true; if !',' } } }')+' }'
slot=slot.replace('app.device.again(f, body(n.bytes))','accepted')
flush=one(code,'if !app.device.Disk.settled(').replace('app.device.Disk.settled("slots")','settled')
fold='let good = prefix\n    '+slot
check('fold_slot','prefix: bool, accepted: bool',fold+'\n    good','ret == (prefix && accepted)')
check('ack','prefix: bool, accepted: bool, settled: bool',fold+'\n    '+flush+'\n    good',
    'ret == (settled && accepted && prefix)')
# The durability model is explicit. A rename in an unflushed directory
# may survive a crash or revert, and only whole images are observable.
check('recover','old: u64, fresh: u64, accepted: bool, settled: bool, survives: bool',
    'if accepted && (settled || survives) { fresh } else { old }',
    'if !accepted { ret == old } else { if settled { ret == fresh } else { ret == old || ret == fresh } }','u64')
check('ack_implies_recovery','old: u64, fresh: u64, prefix: bool, accepted: bool, settled: bool, survives: bool',
    'if ack(prefix, accepted, settled) { recover(old, fresh, accepted, settled, survives) == fresh } else { true }','ret == true')
(dst/'body.blood').write_text('\n'.join(body)+'\n')
