"""Source projections and a separate per-slot crash semantics."""
from pathlib import Path
import sys,shutil,hashlib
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
def check(name,args,impl,post,ret='bool',pre=None):
    condition=f'priv fn pre_{name}({args}) -> bool {{ {pre} }}' if pre else ''
    guard=f'pre: pre_{name}, ' if pre else ''
    body.append('fn '+name+'('+args+') -> '+ret+' {\n    '+impl+'\n}')
    (spec/(name+'_spec.blood')).write_text(f'''namespace vproof
{condition}
priv fn post_{name}({args}, ret: {ret}) -> bool {{ {post} }}
@derive(Copy)
@verify.Contract(target: {name}, {guard}post: post_{name}, total: true)
priv struct {name.title().replace('_','')}Spec {{}}
''')
again=one(device,'pub fn again(').split('needs { Disk } { ')[1][:-2]
check('saved', 'soon: Option<bool>, fallback: bool',
    again.replace('Disk.soon(name, bytes)','soon').replace('Disk.write(name, bytes)','fallback'),
    'match soon { .Some(b) => ret == b, .None => ret == fallback }')
# The same vault's later share is preferred; whether it is the same vault is asked on the line before.
one(stored,'let same = blob_of_vault(there.vault)? == blob_of_vault(s.vault)?')
newer=one(stored,'if same && there.epoch()').split('if ',1)[1].split(' { return .Some(move there) }')[0]
check('prefer_disk','disk: u32, local: u32, same: bool',
    newer.replace('there.epoch()?','disk').replace('s.epoch()?','local'),
    'if same { if ret { local < disk } else { disk <= local } } else { ret == false }')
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
# Pin complete functions used by the following control-flow projections.
pins={
    'Stored.saved_with': 'deba04b1661603ba60acc7fbe7ac2ec78c7f15774ca1e968c98731b147cedc2f',
    # Since b3ae493f a damaged slot is as none to a decoy made anew, and to nothing else.
    # Since 78cea190 another vault in the slot is refused to a vault, and written over by a decoy alone.
    'newer_in_slot': '09b18b2c75479a8aca881d8f328e93011766361ed3a19f54f67f298ee0a7798b',
    # Since the secure session's change the room for the log's bytes is s.log_room(), not 65536: the
    # order of the read, the seal and the mark, which the model follows, is as it was.
    'Stored.sealed': '993e65b1820f591a063c8864eeb3a1e5cbe4323f40b773d78a5ed3d462bb9441',
    # Its last step reads the sealed bytes once more (reads_back) and fails where they do not say what they
    # were made of: then nothing is written, which the model has as `survives` false.
    'Stored.sealed_in': 'ab857bfd66f7523b9668b5b07cdd2298fdf52fe4d494e1629540a66832b186a5',
}
for name,expected in pins.items():
    i=stored.index('fn '+name+'(')
    text=stored[i:stored.index('\n}',i)+2]
    if hashlib.sha256(text.encode()).hexdigest()!=expected:
        raise ValueError(name+' changed. Review the storage projection.')

# Existing slot, same vault (another vault's slot is refused to a vault: nothing is written).
# Existing slot, same vault. A sound cache hit means no more recent
# disk share. All other successful reads take the original comparison.
# survives accounts for all remaining operations as one outcome.
# readable is false when the disk gives no answer or the slot does not load: then nothing is
# written. One case is no step of this model: a decoy made anew (`anew`) writes over a slot that
# its seal does not open (b3ae493f). Such a slot has no epoch to compare.
check('epoch_step',
    'disk: u32, local: u32, held: bool, readable: bool, marked: bool, survives: bool',
    """if !held { return disk }
    if !readable { return disk }
    let next = if marked { local } else if prefer_disk(disk, local, true) { disk } else { local }
    if survives { next } else { disk }""",
    'ret >= disk && (if held && readable && survives { ret >= local && (ret == local || ret == disk) } else { ret == disk })',
    'u32', 'marked == false || disk <= local')
(dst/'proofs').mkdir()
shutil.copyfile(Path(__file__).with_name('epochs.proof'),dst/'proofs/epochs.proof')
(dst/'body.blood').write_text('\n'.join(body)+'\n')
