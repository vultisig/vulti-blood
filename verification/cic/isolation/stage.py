"""Extract the first branch of each guarded operation, before any other statement."""
from pathlib import Path
import re, shutil, sys
root, out = map(Path, sys.argv[1:])
here = Path(__file__).resolve().parent
dst = out / 'apps/vproof'
(dst / 'specs').mkdir(parents=True)
(dst / 'proofs').mkdir()
for name in ['specs/isolation_spec.blood','proofs/isolation.proof']:
    shutil.copyfile(here / Path(name).name, dst / name)
shutil.copyfile(here.parent / 'time/package.blood', dst / 'package.blood')
ops = [
    ('stored', 'Stored.set_main', 'return'),
    ('stored', 'Stored.is_main', 'return false'),
    ('beside', 'is_main', 'return false'),
    ('refresh', 'after_unlock', 'return false'),
    ('keychange', 'Stored.new_keys', 'app.call.end(share); return'),
    ('keychange', 'Stored.repin_decoy', 'return'),
    ('session', 'Open.mirrored', 'return .None'),
]
lines = ['namespace vproof', 'fn protected_step(decoy: bool, op: u8, slot: u64, prior: u64, proposed: u64) -> u64 {']
guards = []
for i, (module, name, stop) in enumerate(ops):
    src = (root / 'blood/ui_app/core' / (module+'.blood')).read_text()
    guard, = re.findall(r'^(?:pub )?fn '+re.escape(name)+r'\([^\n]+ \{\n    if (.+?) \{ '+re.escape(stop)+r' \}$', src, re.M)
    guard = re.sub(r'\b(?:o\.stored|s|v)\.decoy_slot\b','slot',guard)
    guard = re.sub(r'\b(?:o\.stored|s|v)\.decoy\b','decoy',guard)
    guards.append(guard)
# Group identical guards only after validating every entry point.
if len(set(guards[:5])) != 1 or len(set(guards[5:])) != 1:
    raise ValueError('guard groups diverged')
lines.append(f'    if op < 5 {{ if {guards[0]} {{ return prior }}; return proposed }}')
lines.append(f'    if op < 7 {{ if {guards[5]} {{ return prior }}; return proposed }}')
lines += ['    prior', '}']
(dst / 'body.blood').write_text('\n'.join(lines)+'\n')
