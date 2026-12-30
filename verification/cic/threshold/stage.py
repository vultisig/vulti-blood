"""Project early exits in all three combine implementations into Boolean gates."""
from pathlib import Path
import sys, shutil
root, out = map(Path, sys.argv[1:])
here = Path(__file__).resolve().parent
dst = out / 'apps/vproof'
(dst/'specs').mkdir(parents=True)
(dst/'proofs').mkdir()
shutil.copyfile(here.parent/'time/package.blood', dst/'package.blood')
for name in ['specs/gates_spec.blood','proofs/threshold.proof']:
    shutil.copyfile(here/Path(name).name, dst/name)
for curve in ['ed','p256','p384']:
    src = (root/f'blood/unlock/unlock_{curve}.blood').read_text()
    body = src.split('pub fn combine(')[1].split('\n}')[0]
    expected = [
        'let need = public.threshold.to_u64()',
        'if partials.len() < need { fail .NotEnoughDevices { need, have: partials.len() } }',
        'for i in 0..need { ids.push(partials[i].id) }',
        'unlock.shares.check_ids(ids)?',
        'for i in 0..need {\n        let p = partials[i]',
        'if p.epoch != public.epoch { fail .EpochMismatch }',
        'let .Some(vs) = public.verification_share(p.id) else { fail unlock.BadPartial { device: p.id } }',
        'if !(ok1 && ok2) { fail unlock.BadPartial { device: p.id } }',
    ]
    offset = 0
    for fragment in expected:
        offset = body.index(fragment,offset) + len(fragment)
(dst/'body.blood').write_text('''namespace vproof
fn sufficient(have: u64, need: u8, ids: bool) -> bool {
    if have < need.to_u64() { return false }
    ids
}
fn valid_partial(epoch: u32, current: u32, member: bool, ok1: bool, ok2: bool) -> bool {
    if epoch != current { return false }
    if !member { return false }
    if !(ok1 && ok2) { return false }
    true
}
fn advance(prefix: bool, accepted: bool) -> bool {
    if !prefix { return false }
    accepted
}
''')
